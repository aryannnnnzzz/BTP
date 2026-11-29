"""Minimal HTML -> .docx converter (Python standard library only).
Supports the subset used in the report HTML: h1/h2/h3, p (class cap/eq/sub, align=center),
ul/ol/li, table/tr/th/td (border, width %, background), img (width px), b/i/sub/sup/br,
and class="code" cells. Produces native Word headings, lists, tables and inline images."""
import sys, os, re, zipfile, struct
from html.parser import HTMLParser
from xml.sax.saxutils import escape

TEXT_W = 11906 - 2 * 1134          # A4 width minus 2 cm margins, in twips (dxa)
EMU_PER_PX = 9525

def png_size(path):
    with open(path, 'rb') as f:
        head = f.read(24)
    w, h = struct.unpack('>II', head[16:24])
    return w, h

def style_bg(style):
    m = re.search(r'background\s*:\s*#([0-9a-fA-F]{6})', style or '')
    return m.group(1).upper() if m else None

class Parser(HTMLParser):
    def __init__(self, base):
        super().__init__(convert_charrefs=True)
        self.base = base
        self.blocks = []
        self.fmt = []            # stack of active inline formats
        self.cur = None          # current paragraph: dict(kind, runs, props)
        self.list_stack = []     # 'ul' / 'ol' ids
        self.ol_count = 0
        self.table = None        # dict(rows, border, bg, ...)
        self.row = None
        self.cell = None
        self.in_body = False
        self.in_style = False
        self.cls_stack = []

    # ---- helpers ----
    def flags(self):
        f = set(self.fmt)
        return f

    def start_par(self, kind='p', **props):
        self.cur = {'kind': kind, 'runs': [], 'props': props}

    def end_par(self):
        if self.cur is None:
            return
        runs = self.cur['runs']
        # trim whitespace
        while runs and runs[0][0] == 'text' and not runs[0][1].strip():
            runs.pop(0)
        if runs and runs[0][0] == 'text':
            runs[0] = ('text', runs[0][1].lstrip(), runs[0][2])
        while runs and runs[-1][0] == 'text' and not runs[-1][1].strip():
            runs.pop()
        if runs and runs[-1][0] == 'text':
            runs[-1] = ('text', runs[-1][1].rstrip(), runs[-1][2])
        for k in range(1, len(runs)):
            if runs[k][0] == 'text' and runs[k - 1][0] == 'br':
                runs[k] = ('text', runs[k][1].lstrip(), runs[k][2])
        target = self.cell['pars'] if self.cell is not None else self.blocks
        if runs or self.cur['kind'] == 'img':
            target.append(self.cur)
        self.cur = None

    # ---- parser callbacks ----
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        cls = a.get('class', '')
        if tag == 'style':
            self.in_style = True; return
        if tag == 'body':
            self.in_body = True; return
        if not self.in_body:
            return
        if tag in ('h1', 'h2', 'h3'):
            self.end_par(); self.start_par(tag)
        elif tag == 'p':
            self.end_par()
            self.start_par('p', cls=cls, align=a.get('align', ''), style=a.get('style', ''))
        elif tag in ('ul', 'ol'):
            self.end_par()
            if tag == 'ol':
                self.ol_count += 1
                self.list_stack.append(('ol', self.ol_count))
            else:
                self.list_stack.append(('ul', 0))
        elif tag == 'li':
            self.end_par()
            kind, num = self.list_stack[-1] if self.list_stack else ('ul', 0)
            self.start_par('li', list=kind, num=num)
        elif tag == 'table':
            self.end_par()
            self.table = {'rows': [], 'border': a.get('border', '0') != '0',
                          'bg': style_bg(a.get('style', '')), 'style': a.get('style', '')}
        elif tag == 'tr':
            self.row = []
        elif tag in ('td', 'th'):
            self.end_par()
            w = a.get('width', '')
            self.cell = {'pars': [], 'th': tag == 'th', 'width': w,
                         'bg': style_bg(a.get('style', '')) or (self.table['bg'] if self.table else None),
                         'code': 'code' in cls, 'align': a.get('align', '')}
            self.start_par('p', cls=cls, align=a.get('align', ''))
            if self.cell['code']:
                self.fmt.append('mono')
        elif tag == 'img':
            src = os.path.join(self.base, a['src'])
            width = int(a.get('width', '600'))
            img = {'kind': 'img', 'runs': [], 'props': {'src': src, 'width': width}}
            if self.cell is not None:
                # image inside a table cell: close the open paragraph and add an image paragraph
                self.end_par()
                self.cell['pars'].append(img)
                self.start_par('p', align='center')
            else:
                prev_align = self.cur['props'].get('align', '') if self.cur else ''
                self.end_par()
                img['props']['align'] = 'center' if prev_align == 'center' or True else ''
                self.blocks.append(img)
                self.start_par('p')
        elif tag == 'br':
            if self.cur is not None:
                self.cur['runs'].append(('br', '', set()))
        elif tag in ('b', 'strong'):
            self.fmt.append('b')
        elif tag in ('i', 'em'):
            self.fmt.append('i')
        elif tag == 'sub':
            self.fmt.append('sub')
        elif tag == 'sup':
            self.fmt.append('sup')

    def handle_endtag(self, tag):
        if tag == 'style':
            self.in_style = False; return
        if not self.in_body:
            return
        if tag in ('h1', 'h2', 'h3', 'p', 'li'):
            self.end_par()
        elif tag in ('ul', 'ol'):
            self.end_par()
            if self.list_stack:
                self.list_stack.pop()
        elif tag in ('td', 'th'):
            self.end_par()
            if self.cell and self.cell['code'] and 'mono' in self.fmt:
                self.fmt.remove('mono')
            self.row.append(self.cell)
            self.cell = None
        elif tag == 'tr':
            self.table['rows'].append(self.row); self.row = None
        elif tag == 'table':
            self.blocks.append({'kind': 'table', 'table': self.table, 'runs': [], 'props': {}})
            self.table = None
        elif tag in ('b', 'strong', 'i', 'em', 'sub', 'sup'):
            key = {'strong': 'b', 'em': 'i'}.get(tag, tag)
            for k in range(len(self.fmt) - 1, -1, -1):
                if self.fmt[k] == key:
                    del self.fmt[k]; break
        elif tag == 'body':
            self.end_par(); self.in_body = False

    def handle_data(self, data):
        if self.in_style or not self.in_body:
            return
        if self.cur is None:
            if not data.strip():
                return
            self.start_par('p')
        mono = 'mono' in self.fmt
        text = data if mono else re.sub(r'\s+', ' ', data)
        if mono:
            text = text.replace('\n', '')
        if text:
            self.cur['runs'].append(('text', text, self.flags()))

# ------------------------------------------------------------------ XML writers
class Writer:
    def __init__(self):
        self.media = []          # (zip name, src path)
        self.rels = []           # (rId, type, target)
        self.img_id = 0

    def run_xml(self, kind, text, f, base_rpr=''):
        rpr = base_rpr
        if 'b' in f: rpr += '<w:b/>'
        if 'i' in f: rpr += '<w:i/>'
        if 'mono' in f: rpr += '<w:rFonts w:ascii="Consolas" w:hAnsi="Consolas" w:cs="Consolas"/><w:sz w:val="17"/>'
        if 'sub' in f: rpr += '<w:vertAlign w:val="subscript"/>'
        if 'sup' in f: rpr += '<w:vertAlign w:val="superscript"/>'
        rpr_xml = f'<w:rPr>{rpr}</w:rPr>' if rpr else ''
        if kind == 'br':
            return f'<w:r>{rpr_xml}<w:br/></w:r>'
        return f'<w:r>{rpr_xml}<w:t xml:space="preserve">{escape(text)}</w:t></w:r>'

    def image_xml(self, src, width_px, max_twips=None):
        self.img_id += 1
        n = self.img_id
        name = f'media/image{n}.png'
        rid = f'rIdImg{n}'
        self.media.append((name, src))
        self.rels.append((rid, 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image', name))
        pw, ph = png_size(src)
        cx = int(width_px * EMU_PER_PX)
        if max_twips:
            cx = min(cx, int(max_twips * 635))   # 1 twip = 635 EMU
        cy = int(cx * ph / pw)
        return (f'<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">'
                f'<wp:extent cx="{cx}" cy="{cy}"/><wp:docPr id="{n}" name="Picture {n}"/>'
                f'<wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr>'
                f'<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
                f'<pic:pic><pic:nvPicPr><pic:cNvPr id="{n}" name="image{n}.png"/><pic:cNvPicPr/></pic:nvPicPr>'
                f'<pic:blipFill><a:blip r:embed="{rid}"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
                f'<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="{cx}" cy="{cy}"/></a:xfrm>'
                f'<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic>'
                f'</a:graphicData></a:graphic></wp:inline></w:drawing></w:r>')

    def par_xml(self, p, in_cell=False, cell_w=None, th=False):
        kind, runs, props = p['kind'], p['runs'], p['props']
        ppr, base_rpr = '', ''
        if kind == 'img':
            maxw = cell_w - 120 if cell_w else TEXT_W
            return (f'<w:p><w:pPr><w:pStyle w:val="Figure"/><w:jc w:val="center"/></w:pPr>'
                    f'{self.image_xml(props["src"], props["width"], maxw)}</w:p>')
        if kind == 'h1':
            ppr = '<w:pStyle w:val="Title"/>'
        elif kind == 'h2':
            ppr = '<w:pStyle w:val="Heading1"/>'
        elif kind == 'h3':
            ppr = '<w:pStyle w:val="Heading2"/>'
        elif kind == 'li':
            numid = 1 if props.get('list') == 'ul' else 1 + props.get('num', 1)
            ppr = f'<w:pStyle w:val="ListParagraph"/><w:numPr><w:ilvl w:val="0"/><w:numId w:val="{numid}"/></w:numPr>'
        else:
            cls = props.get('cls', '')
            if in_cell:
                ppr = '<w:pStyle w:val="TableText"/>'
            elif 'cap' in cls:
                ppr = '<w:pStyle w:val="Caption"/>'
            elif 'eq' in cls:
                ppr = '<w:pStyle w:val="Equation"/>'
            elif 'sub' in cls:
                ppr = '<w:pStyle w:val="Subtitle"/>'
            elif 'font-size:9pt' in props.get('style', '').replace(' ', ''):
                ppr = '<w:pStyle w:val="Note"/>'
            if props.get('align') == 'center':
                ppr += '<w:jc w:val="center"/>'
        if th:
            base_rpr = '<w:b/>'
        body = ''.join(self.run_xml(k, t, f, base_rpr) for k, t, f in runs)
        return f'<w:p><w:pPr>{ppr}</w:pPr>{body}</w:p>'

    def table_xml(self, t):
        rows = t['rows']
        ncol = max(len(r) for r in rows)
        # column widths from the first row that gives % widths, else equal
        widths = None
        for r in rows:
            if len(r) == ncol and all(c['width'].endswith('%') for c in r if c['width']):
                pct = [float(c['width'][:-1]) if c['width'] else None for c in r]
                if any(p is not None for p in pct):
                    known = sum(p for p in pct if p is not None)
                    rest = [i for i, p in enumerate(pct) if p is None]
                    for i in rest:
                        pct[i] = (100 - known) / len(rest)
                    widths = [int(TEXT_W * p / 100) for p in pct]
                    break
        if widths is None:
            widths = [TEXT_W // ncol] * ncol
        widths[-1] = TEXT_W - sum(widths[:-1])
        bcol = 'C9CED6'
        m = re.search(r'border\s*:\s*1px solid #([0-9a-fA-F]{6})', t['style'] or '')
        if m: bcol = m.group(1).upper()
        if t['border']:
            borders = ''.join(f'<w:{s} w:val="single" w:sz="4" w:space="0" w:color="{bcol}"/>' for s in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'))
        else:
            borders = ''.join(f'<w:{s} w:val="nil"/>' for s in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'))
        x = [f'<w:tbl><w:tblPr><w:tblW w:w="{TEXT_W}" w:type="dxa"/><w:tblBorders>{borders}</w:tblBorders>'
             f'<w:tblLayout w:type="fixed"/><w:tblCellMar><w:top w:w="40" w:type="dxa"/><w:left w:w="80" w:type="dxa"/>'
             f'<w:bottom w:w="40" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>']
        x += [f'<w:gridCol w:w="{w}"/>' for w in widths]
        x.append('</w:tblGrid>')
        for ri, r in enumerate(rows):
            is_head = all(c['th'] for c in r)
            trpr = '<w:trPr><w:cantSplit/>' + ('<w:tblHeader/>' if is_head and ri == 0 else '') + '</w:trPr>'
            x.append(f'<w:tr>{trpr}')
            ci = 0
            for c in r:
                span = 1
                if len(r) < ncol and c is r[-1]:
                    span = ncol - len(r) + 1
                w = sum(widths[ci:ci + span]); ci += span
                shade = 'EEF3F8' if c['th'] else c['bg']
                tcpr = f'<w:tcW w:w="{w}" w:type="dxa"/>'
                if span > 1: tcpr += f'<w:gridSpan w:val="{span}"/>'
                if shade: tcpr += f'<w:shd w:val="clear" w:color="auto" w:fill="{shade}"/>'
                pars = c['pars'] or [{'kind': 'p', 'runs': [], 'props': {}}]
                body = ''.join(self.par_xml(p, in_cell=True, cell_w=w, th=c['th']) for p in pars)
                x.append(f'<w:tc><w:tcPr>{tcpr}</w:tcPr>{body}</w:tc>')
            x.append('</w:tr>')
        x.append('</w:tbl>')
        # spacer paragraph after a table
        x.append('<w:p><w:pPr><w:pStyle w:val="Spacer"/></w:pPr></w:p>')
        return ''.join(x)

STYLES = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Calibri" w:cs="Calibri"/><w:sz w:val="22"/><w:szCs w:val="22"/><w:color w:val="1B1F24"/><w:lang w:val="en-GB"/></w:rPr></w:rPrDefault>
<w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="264" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>
<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>
<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="0" w:after="80"/></w:pPr><w:rPr><w:b/><w:color w:val="1F4E79"/><w:sz w:val="36"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Subtitle"><w:name w:val="Subtitle"/><w:basedOn w:val="Normal"/><w:qFormat/><w:pPr><w:spacing w:after="160"/></w:pPr><w:rPr><w:color w:val="5A6270"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:keepLines/><w:pBdr><w:bottom w:val="single" w:sz="6" w:space="1" w:color="1F4E79"/></w:pBdr><w:spacing w:before="280" w:after="120"/><w:outlineLvl w:val="0"/></w:pPr><w:rPr><w:b/><w:color w:val="1F4E79"/><w:sz w:val="28"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:keepLines/><w:spacing w:before="200" w:after="80"/><w:outlineLvl w:val="1"/></w:pPr><w:rPr><w:b/><w:sz w:val="24"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="ListParagraph"><w:name w:val="List Paragraph"/><w:basedOn w:val="Normal"/><w:qFormat/><w:pPr><w:spacing w:after="60"/><w:ind w:left="720"/></w:pPr></w:style>
<w:style w:type="paragraph" w:styleId="Caption"><w:name w:val="caption"/><w:basedOn w:val="Normal"/><w:qFormat/><w:pPr><w:jc w:val="center"/><w:spacing w:before="40" w:after="200"/></w:pPr><w:rPr><w:i/><w:color w:val="5A6270"/><w:sz w:val="18"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Figure"><w:name w:val="Figure"/><w:basedOn w:val="Normal"/><w:pPr><w:keepNext/><w:jc w:val="center"/><w:spacing w:before="120" w:after="0"/></w:pPr></w:style>
<w:style w:type="paragraph" w:styleId="Equation"><w:name w:val="Equation"/><w:basedOn w:val="Normal"/><w:pPr><w:shd w:val="clear" w:color="auto" w:fill="EEF3F8"/><w:pBdr><w:left w:val="single" w:sz="18" w:space="6" w:color="1F4E79"/></w:pBdr><w:spacing w:before="60" w:after="160"/><w:ind w:left="200"/></w:pPr><w:rPr><w:rFonts w:ascii="Cambria Math" w:hAnsi="Cambria Math"/><w:sz w:val="21"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="TableText"><w:name w:val="Table Text"/><w:basedOn w:val="Normal"/><w:pPr><w:spacing w:after="20" w:line="240" w:lineRule="auto"/></w:pPr><w:rPr><w:sz w:val="19"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Note"><w:name w:val="Note"/><w:basedOn w:val="Normal"/><w:rPr><w:color w:val="5A6270"/><w:sz w:val="18"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Spacer"><w:name w:val="Spacer"/><w:basedOn w:val="Normal"/><w:pPr><w:spacing w:after="0" w:line="120" w:lineRule="exact"/></w:pPr><w:rPr><w:sz w:val="8"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Footer"><w:name w:val="footer"/><w:basedOn w:val="Normal"/><w:pPr><w:jc w:val="center"/></w:pPr><w:rPr><w:color w:val="5A6270"/><w:sz w:val="18"/></w:rPr></w:style>
<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/><w:tblPr><w:tblInd w:w="0" w:type="dxa"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="108" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/><w:right w:w="108" w:type="dxa"/></w:tblCellMar></w:tblPr></w:style>
</w:styles>'''

def numbering_xml(n_ol):
    ab = ('<w:abstractNum w:abstractNumId="0"><w:multiLevelType w:val="singleLevel"/>'
          '<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="bullet"/><w:lvlText w:val="•"/><w:lvlJc w:val="left"/>'
          '<w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/></w:rPr></w:lvl></w:abstractNum>'
          '<w:abstractNum w:abstractNumId="1"><w:multiLevelType w:val="singleLevel"/>'
          '<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/><w:lvlJc w:val="left"/>'
          '<w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr></w:lvl></w:abstractNum>')
    nums = '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
    for k in range(1, n_ol + 1):
        nums += (f'<w:num w:numId="{1 + k}"><w:abstractNumId w:val="1"/>'
                 f'<w:lvlOverride w:ilvl="0"><w:startOverride w:val="1"/></w:lvlOverride></w:num>')
    return ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
            + ab + nums + '</w:numbering>')

FOOTER = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<w:ftr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
          '<w:p><w:pPr><w:pStyle w:val="Footer"/></w:pPr><w:r><w:t xml:space="preserve">Page </w:t></w:r>'
          '<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>'
          '<w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>1</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r>'
          '</w:p></w:ftr>')

def convert(html_path, out_path, title):
    base = os.path.dirname(html_path)
    p = Parser(base)
    p.feed(open(html_path, encoding='utf-8').read())
    p.end_par()
    w = Writer()
    body = []
    for b in p.blocks:
        if b['kind'] == 'table':
            body.append(w.table_xml(b['table']))
        else:
            body.append(w.par_xml(b))
    sect = ('<w:sectPr><w:footerReference w:type="default" r:id="rIdFooter1"/>'
            '<w:pgSz w:w="11906" w:h="16838"/>'
            '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="567" w:footer="567" w:gutter="0"/></w:sectPr>')
    doc = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
           '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
           'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
           'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
           'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
           'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
           '<w:body>' + ''.join(body) + sect + '</w:body></w:document>')
    rels = [('rIdStyles', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles', 'styles.xml'),
            ('rIdNumbering', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering', 'numbering.xml'),
            ('rIdSettings', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings', 'settings.xml'),
            ('rIdFooter1', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer', 'footer1.xml')] + w.rels
    doc_rels = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
                '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                + ''.join(f'<Relationship Id="{i}" Type="{t}" Target="{g}"/>' for i, t, g in rels) + '</Relationships>')
    ctypes = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
              '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
              '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
              '<Default Extension="xml" ContentType="application/xml"/>'
              '<Default Extension="png" ContentType="image/png"/>'
              '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
              '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
              '<Override PartName="/word/numbering.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/>'
              '<Override PartName="/word/settings.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml"/>'
              '<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>'
              '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
              '</Types>')
    root_rels = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
                 '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                 '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
                 '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
                 '</Relationships>')
    settings = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
                '<w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
                '<w:defaultTabStop w:val="720"/><w:compat><w:compatSetting w:name="compatibilityMode" '
                'w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat></w:settings>')
    core = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
            'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
            f'<dc:title>{escape(title)}</dc:title></cp:coreProperties>')
    if os.path.exists(out_path):
        os.remove(out_path)
    with zipfile.ZipFile(out_path, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml', ctypes)
        z.writestr('_rels/.rels', root_rels)
        z.writestr('docProps/core.xml', core)
        z.writestr('word/document.xml', doc)
        z.writestr('word/styles.xml', STYLES)
        z.writestr('word/numbering.xml', numbering_xml(p.ol_count))
        z.writestr('word/settings.xml', settings)
        z.writestr('word/footer1.xml', FOOTER)
        z.writestr('word/_rels/document.xml.rels', doc_rels)
        for name, src in w.media:
            z.write(src, 'word/' + name)
    n_tab = sum(1 for b in p.blocks if b['kind'] == 'table')
    n_par = sum(1 for b in p.blocks if b['kind'] != 'table')
    print(f'{os.path.basename(out_path)}: {n_par} paragraphs, {n_tab} tables, {len(w.media)} images, {p.ol_count} numbered lists')

if __name__ == '__main__':
    rep = sys.argv[1]
    convert(os.path.join(rep, 'word_short.html'), os.path.join(rep, 'Two_Stage_VI_Controller_Report_Short.docx'),
            'Two-Stage SOC-Aware Virtual Inertia Controller – Short Report')
    convert(os.path.join(rep, 'word_stage2.html'), os.path.join(rep, 'Stage2_Sugeno_Fuzzy_Scheduler_Report.docx'),
            'Stage 2 – SOC-Aware Sugeno Fuzzy Scheduler')

function run_peak_zoom(win)
%RUN_PEAK_ZOOM  Close-up (zoomed) plots of the frequency peaks: base paper vs SMC + MPC.
%  Run from THIS folder:   matlab -batch "run_peak_zoom"
%  Two zoom levels are saved for every scenario:
%    peak_zoom_<scenario>.png     : 50 ms before to 2 s after each step (dip + recovery)
%    peak_closeup_<scenario>.png  : 5 ms before to 100 ms after each step (shape of the dip)
%  Optional: run_peak_zoom([before after]) replaces the first window (seconds).
%
%  Uses the already-tuned controller (stage1_smc.mat, stage2_mpc.mat) - no retuning.
%  For every scenario it finds each disturbance step, simulates EO-FOPI,
%  OSTIT2F-FOPI and SMC + MPC with a fine 0.2 ms step (every sample stored), and
%  saves one figure per scenario and zoom level, with one panel per step.
%  Frequency is plotted in mHz (1 mHz = 0.001 Hz). Peaks are marked and listed
%  in peaks.csv. Output: results_<date>_peak_zoom\
if nargin < 1 || isempty(win), win = [0.05 2.0]; end
wins = {win, [0.005 0.1]};  tags = {'peak_zoom', 'peak_closeup'};
here = fileparts(mfilename('fullpath'));
cd(here);
addpath(fullfile(here, 'code'));
assert(startsWith(which('sim_mg'), fullfile(here, 'code')), 'run_peak_zoom: sim_mg resolves outside this folder');

outDir = fullfile(here, ['results_' datestr(now, 'yyyymmdd_HHMM') '_peak_zoom']);
mkdir(outDir);
diary(fullfile(outDir, 'log.txt'));
cleanup = onCleanup(@() diary('off'));
set(0, 'DefaultFigureVisible', 'off');

P = mg_params();
L1 = load('stage1_smc.mat', 'C1');  L2 = load('stage2_mpc.mat', 'S2');
Cp = ctrl_presets('eo_fopi');  Cp.Tf = 0;
Co = ctrl_presets('ostit2f');  Co.Tf = 0;
%        controller  stage2  name                    colour             width style
ctrl = {Cp,    [],    'EO-FOPI (paper)',        [0.00 0.45 0.74], 2.8, '-';
        Co,    [],    'OSTIT2F-FOPI (paper)',   [0.85 0.33 0.10], 1.4, '--';
        L1.C1, L2.S2, 'SMC + MPC (proposed)',   [0.47 0.67 0.19], 2.0, '-'};
short = {'EO', 'OSTIT2F', 'SMC+MPC'};
o = sim_options();  o.dt = 2e-4;  o.decim = 1;      % keep every sample for the zoom

scen = {'I','II','III','IV','S5_lowSOC','S6_highSOC'};
rows = {};
for s = 1:numel(scen)
    sc = mg_scenarios(scen{s});
    % disturbance step times = where any load/RES input changes (plus t = 0)
    tg = (0:0.01:sc.T)';  D = sc.dist(tg);
    tev = [0; tg(find(any(diff(D) ~= 0, 2)) + 1)];
    r = cell(1, 3);
    for c = 1:3
        r{c} = sim_mg(P, ctrl{c,1}, ctrl{c,2}, sc, o);
    end
    nE = numel(tev);  ncol = min(nE, 3);  nrow = ceil(nE/ncol);
    for w = 1:2
        wv = wins{w};
        if w == 1, tsc = 1; tun = 's'; else, tsc = 1e3; tun = 'ms'; end   % time axis scale
        f = figure('Name', scen{s}, 'Position', [50 50 440*ncol 360*nrow + 70]);
        for e = 1:nE
            ax = subplot(nrow, ncol, e);  hold(ax, 'on');  grid(ax, 'on');
            t0 = tev(e);  t1 = max(t0 - wv(1), 0);  t2 = min(t0 + wv(2), sc.T);
            h = gobjects(1, 3);  ylo = inf;  yhi = -inf;  lab = cell(1, 3);
            for c = 1:3
                k  = r{c}.t >= t1 & r{c}.t <= t2;
                tt = r{c}.t(k);  yy = 1e3*r{c}.df(k);                      % mHz
                h(c) = plot(ax, tsc*(tt - t0), yy, ctrl{c,6}, 'Color', ctrl{c,4}, 'LineWidth', ctrl{c,5});
                ka = tt >= t0;  tp = tt(ka);  yp = yy(ka);
                [~, im] = max(abs(yp));
                tpk = tp(im) - t0;  ypk = yp(im);
                atEdge = tp(im) >= t2 - 2*o.dt;                            % still growing at the window end
                if ~atEdge
                    plot(ax, tsc*tpk, ypk, 'o', 'Color', ctrl{c,4}, 'MarkerFaceColor', ctrl{c,4}, 'MarkerSize', 5);
                    lab{c} = sprintf('%s %.2f', short{c}, ypk);
                else
                    lab{c} = sprintf('%s peak later', short{c});
                end
                if w == 1, rows(end+1, :) = {scen{s}, e, t0, ctrl{c,3}, ypk/1e3, 1e3*tpk}; end %#ok<AGROW>
                ylo = min(ylo, min(yy));  yhi = max(yhi, max(yy));
            end
            title(ax, {sprintf('Step at t = %g s', t0), ['peak (mHz): ' strjoin(lab, ' | ')]}, ...
                  'FontWeight', 'normal', 'FontSize', 8.5);
            pad = 0.12*max(yhi - ylo, eps);
            ylim(ax, [ylo - pad, yhi + pad]);  xlim(ax, tsc*[t1 - t0, t2 - t0]);
            xlabel(ax, sprintf('Time after the step (%s)', tun));  ylabel(ax, '\Deltaf (mHz)');
        end
        % leave room at the bottom for one shared legend
        axs = findobj(f, 'Type', 'axes');
        for a = axs'
            p = a.Position;  a.Position = [p(1), 0.10 + p(2)*0.86, p(3), p(4)*0.86];
        end
        lgd = legend(h, ctrl(:,3), 'Orientation', 'horizontal', 'FontSize', 9);
        lgd.Units = 'normalized';
        lgd.Position = [0.5 - lgd.Position(3)/2, 0.01, lgd.Position(3), lgd.Position(4)];
        if w == 1, ttl = 'zoom on the frequency peaks (dip and recovery, 2 s)';
        else, ttl = 'close-up of the first 100 ms after each step'; end
        sgtitle(f, sprintf('Scenario %s – %s', strrep(scen{s}, '_', ' '), ttl), 'FontWeight', 'bold');
        saveas(f, fullfile(outDir, sprintf('%s_%s.png', tags{w}, scen{s})));
        close(f);
    end
    fprintf('Scenario %-10s: %d steps plotted\n', scen{s}, nE);
end

T = cell2table(rows, 'VariableNames', {'Scenario','Step','StepTime_s','Controller','Peak_Hz','TimeToPeak_ms'});
writetable(T, fullfile(outDir, 'peaks.csv'));
fprintf('\nLargest deviation after each step (within 2 s) and time to reach it:\n');
disp(T);
set(0, 'DefaultFigureVisible', 'on');
fprintf('\nAll done. Figures in %s\n', outDir);
end

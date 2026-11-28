function L = smc_linear(C, which)
%SMC_LINEAR  Linear (small-signal) equivalent of the SMC stage 1 for mg_linearize.
%   which = 'eq'  : inside the boundary layer, sat(sv/phi) = sv/phi, so
%                   u1 = (Ks + Ksw)*(e + c*int e)  ->  PI with Kp = Ks + Ksw, Ki = c*Kp
%   which = 'low' : far outside the boundary layer the switching term is a
%                   constant, so the incremental gain is Ks alone
%   Both are checked: the true (saturating) gain always lies between them.
if nargin < 2, which = 'eq'; end
if strcmp(which, 'eq'), kp = C.Ks + C.Ksw; else, kp = C.Ks; end
L = struct('Kp', kp, 'Ki', kp*C.c, 'Kd', 0, 'lam', 1, 'mu', 0, ...
           'Kvi', C.Kvi, 'Dvi', C.Dvi, 'Tf', 0);
end

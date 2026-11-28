function C = vec2smc(x)
%VEC2SMC  Map the SMC stage-1 design vector to a controller struct.
%   x = [Ks c Ksw phi Kvi Dvi]
%     sliding surface   sv = e + c*int(e)              (integral sliding surface)
%     reaching law      u1 = Ks*sv + eta*sat(sv/phi),  eta = Ksw*phi
%                       (Ksw = switching gain inside the boundary layer)
%     virtual rotor     Pc = (Kvi*s + Dvi)/(1 + s*Tinv) * u1   (same as the paper)
%   The FOPI fields are set so that sim_mg's FOPI path is inactive.
C = struct('type','smc', 'Ks',x(1), 'c',x(2), 'Ksw',x(3), 'phi',x(4), ...
           'eta',x(3)*x(4), 'Kvi',x(5), 'Dvi',x(6), 'Tf',0, ...
           'Kp',0, 'Ki',0, 'Kd',0, 'lam',1, 'mu',0);
end

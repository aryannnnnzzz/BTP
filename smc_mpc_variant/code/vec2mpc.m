function S = vec2mpc(x, S)
%VEC2MPC  Map the MPC design vector (log10 of the weights) onto the MPC struct.
%   x = log10([w_soc w_ess w_kh w_pr])
S.w_soc = 10^x(1);
S.w_ess = 10^x(2);
S.w_kh  = 10^x(3);
S.w_pr  = 10^x(4);
end

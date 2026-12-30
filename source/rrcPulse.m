function h = rrcPulse(t, a)
% Root-raised-cosine pulse. t is in symbols, a is the roll-off.
h = zeros(size(t));
z = abs(t) < 1e-8;
s = abs(abs(4*a*t) - 1) < 1e-6;
g = ~(z | s);  x = t(g);
h(g) = (sin(pi*x*(1-a)) + 4*a*x.*cos(pi*x*(1+a))) ./ (pi*x.*(1-(4*a*x).^2));
h(z) = 1 - a + 4*a/pi;
h(s) = a/sqrt(2)*((1+2/pi)*sin(pi/4/a) + (1-2/pi)*cos(pi/4/a));
end

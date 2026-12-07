clc;
clear;
close all;

projectDir = fileparts(mfilename('fullpath'));
addpath(fullfile(projectDir, 'Functions'));

p = [4, 0.55, 0.3];

periods = [2 3 4 5 6 8 10 12 16 20 24 32];
anglesDeg = [0 45 90];

h = bandpassFilter_B(p(1),p(2),p(3));

results = inspectBandpassKernel(h, periods, anglesDeg);
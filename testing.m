clear; close all; clc

receiver_xyz = [-2508506.1541 -4637174.7958 3579499.9356];
sp3_file = 'COD0MGXFIN_20250010000_01D_05M_ORB.SP3';

% Read the SP3 orbit file.
sp3_data = read_sp3(sp3_file);

% Compute azimuth and elevation for the selected constellations.
% The constellation code can be a compact string such as 'GE' for GPS and
% Galileo, or 'all' to keep every satellite constellation present in the SP3.
Tazel = compute_az_el(receiver_xyz, sp3_data, ...
    'minEl', 5, ...
    'constellations', 'GERC');

% Plot satellite sky tracks using one color per constellation.
if ~isempty(Tazel)
    figure;
    ax = polaraxes;
    hold(ax, 'on');

    constellations = unique(extractBetween(Tazel.sat, 1, 1), 'stable');
    colors = constellation_colors();

    for i = 1:numel(constellations)
        constellation = char(constellations(i));
        idx = extractBetween(Tazel.sat, 1, 1) == constellation;

        polarplot(ax, deg2rad(Tazel.az(idx)), 90 - Tazel.el(idx), '.', ...
            'Color', colors.(constellation), ...
            'DisplayName', constellation_name(constellation));
    end

    ax.ThetaZeroLocation = 'top';
    ax.ThetaDir = 'clockwise';
    ax.RLim = [0 90];
    ax.RTick = 0:15:90;
    ax.RTickLabel = string(90 - ax.RTick);

    title('Satellite Skyplot');
    legend('Location', 'bestoutside');
    set(gca, 'Fontsize', 12)
    %exportgraphics(gcf, 'GE.png','Resolution',300);
    exportgraphics(gcf, 'GERC.png','Resolution',300);
end


function colors = constellation_colors()

colors.G = [0.0000 0.4470 0.7410];  % GPS
colors.E = [0.8500 0.3250 0.0980];  % Galileo
colors.R = [0.9290 0.6940 0.1250];  % GLONASS
colors.C = [0.4940 0.1840 0.5560];  % BeiDou
colors.J = [0.4660 0.6740 0.1880];  % QZSS
colors.I = [0.3010 0.7450 0.9330];  % NavIC/IRNSS
colors.S = [0.6350 0.0780 0.1840];  % SBAS

end

function name = constellation_name(code)

switch code
    case 'G'
        name = 'GPS';
    case 'E'
        name = 'Galileo';
    case 'R'
        name = 'GLONASS';
    case 'C'
        name = 'BeiDou';
    case 'J'
        name = 'QZSS';
    case 'I'
        name = 'NavIC/IRNSS';
    case 'S'
        name = 'SBAS';
    otherwise
        name = ['Constellation ' code];
end

end

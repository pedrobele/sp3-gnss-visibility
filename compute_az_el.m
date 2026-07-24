function Tazel = compute_az_el(receiver_xyz, sp3_data, varargin)
%COMPUTE_AZ_EL Compute azimuth and elevation for SP3 satellites.
%
% Tazel = compute_az_el(receiver_xyz, sp3_data)
% Tazel = compute_az_el(receiver_xyz, sp3_data, 'minEl', 3)
% Tazel = compute_az_el(receiver_xyz, sp3_data, 'constellations', 'GE')
%
% INPUTS
%   receiver_xyz : station ECEF coordinates [X Y Z], in meters
%   sp3_data     : SP3 structure with:
%                  sp3_data(i).datetime
%                  sp3_data(i).sat  -> containers.Map
%
% OPTIONS
%   'minEl'          : minimum elevation in degrees. Default = -90
%   'sp3Unit'        : SP3 coordinate unit:
%                      'auto', 'm', or 'km'. Default = 'auto'
%   'constellations' : constellation selection for the output table.
%                      Use 'all' for every constellation, a compact string
%                      such as 'GE' for GPS and Galileo, or a string/cell
%                      array such as ["G" "E"]. Default = 'all'
%
% OUTPUT
%   Tazel : table with one row per epoch and satellite:
%
%           datetime | sat | az | el | X | Y | Z
%
%   az and el are in degrees.
%   X, Y, and Z are in meters.
%
% EXAMPLE
%   receiver_xyz = [-2508506.1541 -4637174.7958 3579499.9356];
%   Tazel = compute_az_el(receiver_xyz, sp3_data, ...
%       'minEl', 3, 'constellations', 'GE');

% -------------------------------------------------------------------------
% Options
% -------------------------------------------------------------------------
ip = inputParser;

addParameter(ip, 'minEl', -90, ...
    @(x) isnumeric(x) && isscalar(x));

addParameter(ip, 'sp3Unit', 'auto', ...
    @(x) ischar(x) || isstring(x));

addParameter(ip, 'constellations', 'all', ...
    @(x) ischar(x) || isstring(x) || iscellstr(x));

parse(ip, varargin{:});

minEl          = ip.Results.minEl;
sp3Unit        = lower(char(ip.Results.sp3Unit));
constellations = parse_constellations(ip.Results.constellations);

% -------------------------------------------------------------------------
% Initial checks
% -------------------------------------------------------------------------
receiver_xyz = receiver_xyz(:).';

if numel(receiver_xyz) ~= 3
    error('receiver_xyz must be a [X Y Z] vector.');
end

if ~isstruct(sp3_data)
    error('sp3_data must be a structure.');
end

if ~all(isfield(sp3_data, {'datetime', 'sat'}))
    error('sp3_data must contain the .datetime and .sat fields.');
end

% -------------------------------------------------------------------------
% Station geodetic coordinates
% -------------------------------------------------------------------------
[lat, lon, ~] = ecef2lla_local(receiver_xyz);

% -------------------------------------------------------------------------
% Detect the SP3 coordinate unit
% -------------------------------------------------------------------------
scale_sp3 = get_sp3_scale(sp3_data, sp3Unit);

% -------------------------------------------------------------------------
% Estimate the maximum number of rows for preallocation
% -------------------------------------------------------------------------
nmax = 0;

for i = 1:numel(sp3_data)

    satmap = sp3_data(i).sat;

    if isa(satmap, 'containers.Map')
        nmax = nmax + satmap.Count;
    end

end

if nmax == 0
    Tazel = empty_azel_table();
    return
end

% -------------------------------------------------------------------------
% Preallocation
% -------------------------------------------------------------------------
time_cell = cell(nmax, 1);
sat_all   = strings(nmax, 1);
az_all    = nan(nmax, 1);
el_all    = nan(nmax, 1);
X_all     = nan(nmax, 1);
Y_all     = nan(nmax, 1);
Z_all     = nan(nmax, 1);

row = 0;

% -------------------------------------------------------------------------
% Loop through SP3 epochs
% -------------------------------------------------------------------------
for i = 1:numel(sp3_data)

    t = sp3_data(i).datetime;

    if isempty(t)
        continue
    end

    if isdatetime(t)
        if ~isscalar(t)
            t = t(1);
        end

        if isnat(t)
            continue
        end
    elseif isnumeric(t)
        if ~isscalar(t)
            t = t(1);
        end

        if isnan(t)
            continue
        end
    end

    satmap = sp3_data(i).sat;

    if isempty(satmap) || ~isa(satmap, 'containers.Map') || satmap.Count == 0
        continue
    end

    sats = keys(satmap);

    for k = 1:numel(sats)

        prn = sats{k};

        if ~use_constellation(prn, constellations)
            continue
        end

        sat_value = satmap(prn);

        % Extract the satellite position.
        sat_pos = get_sat_pos(sat_value);

        if isempty(sat_pos) || numel(sat_pos) < 3
            continue
        end

        sat_pos = sat_pos(:).';
        sat_pos = sat_pos(1:3);

        if any(isnan(sat_pos))
            continue
        end

        % Ensure meters.
        sat_pos = sat_pos * scale_sp3;

        % Receiver-to-satellite vector, in ECEF.
        rho_ecef = sat_pos - receiver_xyz;

        % Convert to local ENU.
        enu = ecef2enu_vector_local(rho_ecef, lat, lon);

        e = enu(1);
        n = enu(2);
        u = enu(3);

        horiz_dist = hypot(e, n);

        % Azimuth is measured clockwise from north.
        az = atan2d(e, n);

        if az < 0
            az = az + 360;
        end

        % Elevation.
        el = atan2d(u, horiz_dist);

        % Elevation mask.
        if el < minEl
            continue
        end

        % Store the output row.
        row = row + 1;

        time_cell{row} = t;
        sat_all(row)   = string(prn);
        az_all(row)    = az;
        el_all(row)    = el;
        X_all(row)     = sat_pos(1);
        Y_all(row)     = sat_pos(2);
        Z_all(row)     = sat_pos(3);

    end
end

% -------------------------------------------------------------------------
% Trim arrays to the actual output size
% -------------------------------------------------------------------------
if row == 0
    Tazel = empty_azel_table();
    return
end

time_cell = time_cell(1:row);
sat_all   = sat_all(1:row);
az_all    = az_all(1:row);
el_all    = el_all(1:row);
X_all     = X_all(1:row);
Y_all     = Y_all(1:row);
Z_all     = Z_all(1:row);

% -------------------------------------------------------------------------
% Convert time values to the final table column
% -------------------------------------------------------------------------
datetime_all = build_time_column(time_cell);

% -------------------------------------------------------------------------
% Build the output table
% -------------------------------------------------------------------------
Tazel = table(datetime_all, sat_all, az_all, el_all, ...
              X_all, Y_all, Z_all, ...
    'VariableNames', {'datetime', 'sat', 'az', 'el', 'X', 'Y', 'Z'});

Tazel.datetime.Format = 'yyyy-MM-dd HH:mm:ss';

end

% =========================================================================
% Empty table
% =========================================================================
function Tazel = empty_azel_table()

Tazel = table( ...
    datetime.empty(0, 1), ...
    strings(0, 1), ...
    zeros(0, 1), ...
    zeros(0, 1), ...
    zeros(0, 1), ...
    zeros(0, 1), ...
    zeros(0, 1), ...
    'VariableNames', {'datetime', 'sat', 'az', 'el', 'X', 'Y', 'Z'});

end

% =========================================================================
% Build a robust time column
% =========================================================================
function time_col = build_time_column(time_cell)

n = numel(time_cell);

if n == 0
    time_col = datetime.empty(0, 1);
    return
end

first_t = time_cell{1};

if isdatetime(first_t)

    % Search for a timezone, if one exists.
    tz = '';

    for i = 1:n
        ti = time_cell{i};

        if isdatetime(ti) && ~isempty(ti.TimeZone)
            tz = ti.TimeZone;
            break
        end
    end

    time_col = NaT(n, 1);

    if ~isempty(tz)
        time_col.TimeZone = tz;
    end

    for i = 1:n

        ti = time_cell{i};

        if ~isscalar(ti)
            ti = ti(1);
        end

        % If the column has a timezone and this time does not, assign it.
        if ~isempty(tz) && isempty(ti.TimeZone)
            ti.TimeZone = tz;
        end

        time_col(i) = ti;

    end

elseif isnumeric(first_t)

    time_col = nan(n, 1);

    for i = 1:n
        ti = time_cell{i};

        if ~isscalar(ti)
            ti = ti(1);
        end

        time_col(i) = ti;
    end

else

    % Rare case: keep values as strings.
    time_col = strings(n, 1);

    for i = 1:n
        time_col(i) = string(time_cell{i});
    end

end

end

% =========================================================================
% Extract the satellite position
% =========================================================================
function sat_pos = get_sat_pos(sat_value)

sat_pos = [];

% Case 1: direct numeric value, for example [X Y Z].
if isnumeric(sat_value)

    if numel(sat_value) >= 3
        sat_pos = sat_value(1:3);
    end

    return
end

% Case 2: structure.
if isstruct(sat_value)

    if isfield(sat_value, 'pos')
        sat_pos = sat_value.pos;
        return
    end

    if isfield(sat_value, 'xyz')
        sat_pos = sat_value.xyz;
        return
    end

    if all(isfield(sat_value, {'X', 'Y', 'Z'}))
        sat_pos = [sat_value.X, sat_value.Y, sat_value.Z];
        return
    end

    if all(isfield(sat_value, {'x', 'y', 'z'}))
        sat_pos = [sat_value.x, sat_value.y, sat_value.z];
        return
    end

end

end

% =========================================================================
% Detect the SP3 coordinate unit
% =========================================================================
function scale_sp3 = get_sp3_scale(sp3_data, sp3Unit)

switch sp3Unit

    case 'm'
        scale_sp3 = 1;
        return

    case 'km'
        scale_sp3 = 1000;
        return

    case 'auto'
        % Continue with automatic detection.

    otherwise
        error('sp3Unit must be ''auto'', ''m'', or ''km''.');

end

sample_pos = [];

for i = 1:numel(sp3_data)

    satmap = sp3_data(i).sat;

    if isempty(satmap) || ~isa(satmap, 'containers.Map') || satmap.Count == 0
        continue
    end

    sats = keys(satmap);

    for k = 1:numel(sats)

        sample_pos = get_sat_pos(satmap(sats{k}));

        if ~isempty(sample_pos) && numel(sample_pos) >= 3
            sample_pos = sample_pos(1:3);

            if all(~isnan(sample_pos))
                break
            end
        end

    end

    if ~isempty(sample_pos) && all(~isnan(sample_pos))
        break
    end

end

if isempty(sample_pos)
    warning('Unable to detect the SP3 coordinate unit. Assuming meters.');
    scale_sp3 = 1;
    return
end

r = norm(sample_pos);

% Typical values:
%   SP3 in km -> position norm near 26000
%   SP3 in m  -> position norm near 26000000
if r < 1e5
    scale_sp3 = 1000;
else
    scale_sp3 = 1;
end

end

% =========================================================================
% Parse the constellation selection
% =========================================================================
function constellations = parse_constellations(selection)

if isstring(selection)
    selection = cellstr(selection(:));
end

if iscell(selection)
    selection = string(selection(:));

    if any(strcmpi(selection, "all"))
        constellations = "all";
        return
    end

    constellations = unique(upper(extractBefore(selection, 2)), 'stable');
    constellations(constellations == "") = [];
    return
end

selection = upper(strtrim(char(selection)));

if strcmpi(selection, 'all')
    constellations = "all";
    return
end

selection = regexprep(selection, '[^A-Z]', '');
constellations = unique(string(cellstr(selection(:))), 'stable');
constellations(constellations == "") = [];

end

% =========================================================================
% Check whether a satellite belongs to the selected constellations
% =========================================================================
function tf = use_constellation(prn, constellations)

if isstring(constellations) && isscalar(constellations) && constellations == "all"
    tf = true;
    return
end

prn = char(prn);

if isempty(prn)
    tf = false;
    return
end

tf = any(constellations == string(upper(prn(1))));

end

% =========================================================================
% Convert ECEF vector to local ENU
% lat/lon in degrees
% =========================================================================
function enu = ecef2enu_vector_local(rho_ecef, lat, lon)

lat = deg2rad(lat);
lon = deg2rad(lon);

R = [ ...
    -sin(lon),              cos(lon),             0; ...
    -sin(lat)*cos(lon),    -sin(lat)*sin(lon),    cos(lat); ...
     cos(lat)*cos(lon),     cos(lat)*sin(lon),    sin(lat)];

enu = R * rho_ecef(:);
enu = enu(:).';

end

% =========================================================================
% ECEF to latitude, longitude, and height conversion, WGS84
% lat/lon in degrees; h in meters
% =========================================================================
function [lat, lon, h] = ecef2lla_local(xyz)

x = xyz(1);
y = xyz(2);
z = xyz(3);

% WGS84
a  = 6378137.0;
f  = 1 / 298.257223563;
e2 = f * (2 - f);

lon = atan2(y, x);
p   = hypot(x, y);

lat = atan2(z, p * (1 - e2));
h   = 0;

for it = 1:10

    N = a / sqrt(1 - e2 * sin(lat)^2);
    h = p / cos(lat) - N;

    lat_new = atan2(z, p * (1 - e2 * N / (N + h)));

    if abs(lat_new - lat) < 1e-13
        lat = lat_new;
        break
    end

    lat = lat_new;

end

N = a / sqrt(1 - e2 * sin(lat)^2);
h = p / cos(lat) - N;

lat = rad2deg(lat);
lon = rad2deg(lon);

end

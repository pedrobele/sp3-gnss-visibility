function sp3 = read_sp3(filename)
%READ_SP3 Read SP3 satellite positions and store epochs as UTC datetimes.
% Output:
%   sp3(k).datetime : scalar datetime in UTC
%   sp3(k).sat      : containers.Map('G01'->struct('pos',[x y z]), ...)

    fid = fopen(filename, 'r');
    if fid == -1
        error('Unable to open SP3 file: %s', filename);
    end

    sp3 = struct('datetime', {}, 'sat', {});
    epoch_idx = 0;

    while ~feof(fid)
        line = fgetl(fid);
        if ~ischar(line) || isempty(line) || numel(line) < 2
            continue;
        end

        % --- Epoch line ---
        if startsWith(line, '*')
            epoch_idx = epoch_idx + 1;

            year   = str2double(line(3:7));
            month  = str2double(line(8:10));
            day    = str2double(line(11:13));
            hour   = str2double(line(14:16));
            minute = str2double(line(17:19));
            second = str2double(line(20:31));

            sp3(epoch_idx).datetime = datetime(year, month, day, hour, minute, second, ...
                                               'TimeZone', 'UTC');
            sp3(epoch_idx).sat = containers.Map();
            continue;
        end

        % --- Satellite position line ---
        if startsWith(line, 'P') && epoch_idx > 0
            prn = strtrim(line(2:4));  % Example: 'G01', 'R05'

            x = str2double(line(5:18))  * 1000;  % km to m
            y = str2double(line(19:32)) * 1000;
            z = str2double(line(33:46)) * 1000;

            sp3(epoch_idx).sat(prn) = struct('pos', [x y z]);
        end
    end

    fclose(fid);
end

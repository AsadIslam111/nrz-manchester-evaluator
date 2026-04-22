classdef pipeline < matlab.apps.AppBase

    % Properties that correspond to app components
    properties (Access = public)
        UIFigure                     matlab.ui.Figure
        Panel2                       matlab.ui.container.Panel
        ErrorOutputEditField         matlab.ui.control.NumericEditField
        ErrorOutputEditFieldLabel    matlab.ui.control.Label
        BEROutputEditField           matlab.ui.control.NumericEditField
        BEROutputEditFieldLabel      matlab.ui.control.Label
        DecodedOutputEditField       matlab.ui.control.EditField
        DecodedOutputEditFieldLabel  matlab.ui.control.Label
        UIAxes2_2                    matlab.ui.control.UIAxes
        UIAxes2                      matlab.ui.control.UIAxes
        UIAxes                       matlab.ui.control.UIAxes
        Panel                        matlab.ui.container.Panel
        Button                       matlab.ui.control.Button
        NoiseSlider                  matlab.ui.control.Slider
        NoiseSliderLabel             matlab.ui.control.Label
        EncodingDropDown             matlab.ui.control.DropDown
        EncodingDropDownLabel        matlab.ui.control.Label
        TextInputEditField           matlab.ui.control.EditField
        TextInputEditFieldLabel      matlab.ui.control.Label
    end

    % Callbacks that handle component events
    methods (Access = private)

        % Button pushed function: Button
        function ButtonPushed(app, ~)
            text = app.TextInputEditField.Value;
encoding_type = app.EncodingDropDown.Value;
noise_prob = app.NoiseSlider.Value;

%% TEXT TO BINARY
binary = reshape(dec2bin(double(text),8).'-'0',1,[]);

%% HAMMING (7,4)
pad = mod(4 - mod(length(binary),4),4);
binary = [binary zeros(1,pad)];

hamming_encoded = zeros(1, (length(binary)/4) * 7);
idx = 1;

for i = 1:4:length(binary)
    d = binary(i:i+3);

    p1 = mod(d(1)+d(2)+d(4),2);
    p2 = mod(d(1)+d(3)+d(4),2);
    p3 = mod(d(2)+d(3)+d(4),2);

    code = [p1 p2 d(1) p3 d(2) d(3) d(4)];
    hamming_encoded(idx:idx+6) = code;
    idx = idx + 7;
end

%% ENCODING (Simulate Both for Comparison)
signal_nrz = zeros(1, 10 * length(hamming_encoded));
for i = 1:length(hamming_encoded)
    signal_nrz((i-1)*10+1 : i*10) = repmat(hamming_encoded(i),1,10);
end

signal_manchester = zeros(1, 10 * length(hamming_encoded));
for i = 1:length(hamming_encoded)
    if hamming_encoded(i)==1
        signal_manchester((i-1)*10+1 : i*10) = [ones(1,5) zeros(1,5)];
    else
        signal_manchester((i-1)*10+1 : i*10) = [zeros(1,5) ones(1,5)];
    end
end

if strcmp(encoding_type,'NRZ')
    signal = signal_nrz;
else
    signal = signal_manchester;
end

%% NOISE INJECTION INTO SIGNAL
% Create exact same noise mask for both for fair comparison
noise_mask = rand(1, length(signal_nrz)) < noise_prob;

noisy_signal_nrz = signal_nrz;
noisy_signal_manchester = signal_manchester;

for i = 1:length(noise_mask)
    if noise_mask(i)
        noisy_signal_nrz(i) = ~noisy_signal_nrz(i);
        noisy_signal_manchester(i) = ~noisy_signal_manchester(i);
    end
end

if strcmp(encoding_type,'NRZ')
    noisy_signal = noisy_signal_nrz;
else
    noisy_signal = noisy_signal_manchester;
end

%% SIGNAL DEMODULATION
noisy_bits_nrz = zeros(1, length(hamming_encoded));
for i = 1:length(noisy_bits_nrz)
    block = noisy_signal_nrz((i-1)*10+1 : i*10);
    if sum(block) > 5
        noisy_bits_nrz(i) = 1;
    else
        noisy_bits_nrz(i) = 0;
    end
end

noisy_bits_manchester = zeros(1, length(hamming_encoded));
for i = 1:length(noisy_bits_manchester)
    block1 = noisy_signal_manchester((i-1)*10+1 : (i-1)*10+5);
    block2 = noisy_signal_manchester((i-1)*10+6 : i*10);
    if sum(block1) > sum(block2)
        noisy_bits_manchester(i) = 1;
    else
        noisy_bits_manchester(i) = 0;
    end
end

if strcmp(encoding_type,'NRZ')
    noisy_bits = noisy_bits_nrz;
else
    noisy_bits = noisy_bits_manchester;
end

%% HAMMING DECODE (Simulate Both)
% NRZ
corrected_nrz = zeros(1, (length(noisy_bits_nrz)/7) * 4);
idx = 1;
error_count_nrz = 0;
for i = 1:7:length(noisy_bits_nrz)
    code = noisy_bits_nrz(i:i+6);
    s1 = mod(code(1)+code(3)+code(5)+code(7),2);
    s2 = mod(code(2)+code(3)+code(6)+code(7),2);
    s3 = mod(code(4)+code(5)+code(6)+code(7),2);
    error_pos = s1 + s2*2 + s3*4;
    if error_pos ~= 0
        code(error_pos) = ~code(error_pos);
        error_count_nrz = error_count_nrz + 1;
    end
    corrected_nrz(idx:idx+3) = [code(3) code(5) code(6) code(7)];
    idx = idx + 4;
end
corrected_nrz = corrected_nrz(1:end-pad);

% Manchester
corrected_manchester = zeros(1, (length(noisy_bits_manchester)/7) * 4);
idx = 1;
error_count_manchester = 0;
for i = 1:7:length(noisy_bits_manchester)
    code = noisy_bits_manchester(i:i+6);
    s1 = mod(code(1)+code(3)+code(5)+code(7),2);
    s2 = mod(code(2)+code(3)+code(6)+code(7),2);
    s3 = mod(code(4)+code(5)+code(6)+code(7),2);
    error_pos = s1 + s2*2 + s3*4;
    if error_pos ~= 0
        code(error_pos) = ~code(error_pos);
        error_count_manchester = error_count_manchester + 1;
    end
    corrected_manchester(idx:idx+3) = [code(3) code(5) code(6) code(7)];
    idx = idx + 4;
end
corrected_manchester = corrected_manchester(1:end-pad);

if strcmp(encoding_type,'NRZ')
    corrected = corrected_nrz;
    error_count = error_count_nrz;
else
    corrected = corrected_manchester;
    error_count = error_count_manchester;
end

%% BINARY TO TEXT
bin_matrix = reshape(corrected,8,[])';
% Ensure valid characters to prevent error when noise is extreme
valid_chars = bin2dec(char(bin_matrix+'0'));
valid_chars(valid_chars > 255) = 63; % Replace broken chars with '?'
decoded_text = char(valid_chars)'; 

%% BER
errors_nrz = sum(binary(1:length(corrected_nrz)) ~= corrected_nrz);
ber_nrz = errors_nrz / length(corrected_nrz);

errors_manchester = sum(binary(1:length(corrected_manchester)) ~= corrected_manchester);
ber_manchester = errors_manchester / length(corrected_manchester);

if strcmp(encoding_type,'NRZ')
    BER = ber_nrz;
else
    BER = ber_manchester;
end

%% OUTPUT
app.DecodedOutputEditField.Value = decoded_text;
app.BEROutputEditField.Value = BER;
app.ErrorOutputEditField.Value = error_count;

%% RE-ENCODE CORRECTED SIGNAL
corrected_signal = zeros(1, 10 * length(corrected));

if strcmp(encoding_type,'NRZ')
    for i = 1:length(corrected)
        corrected_signal((i-1)*10+1 : i*10) = repmat(corrected(i),1,10);
    end
else
    for i = 1:length(corrected)
        if corrected(i)==1
            corrected_signal((i-1)*10+1 : i*10) = [ones(1,5) zeros(1,5)];
        else
            corrected_signal((i-1)*10+1 : i*10) = [zeros(1,5) ones(1,5)];
        end
    end
end

%% PLOTS
cla(app.UIAxes);
stairs(app.UIAxes, signal, 'Color', [0.1 0.8 0.5], 'LineWidth', 1.5);
title(app.UIAxes,'Original Transmission Waveform');
ylim(app.UIAxes, [-0.5 1.5]);

cla(app.UIAxes2);
stairs(app.UIAxes2, noisy_signal, 'Color', [0.9 0.3 0.2], 'LineWidth', 1.2);
title(app.UIAxes2,'Corrupted Noise Waveform');
ylim(app.UIAxes2, [-0.5 1.5]);

cla(app.UIAxes2_2);
stairs(app.UIAxes2_2, corrected_signal, 'Color', [0.2 0.6 1.0], 'LineWidth', 1.5);
title(app.UIAxes2_2,'Corrected Payload (Demodulated)');
ylim(app.UIAxes2_2, [-0.5 1.5]);

%% GENERATE REPORT
injected_bit_errors = sum(hamming_encoded ~= noisy_bits);
final_data_errors = sum(binary(1:length(corrected)) ~= corrected);
fixed_bits = injected_bit_errors - final_data_errors;

if injected_bit_errors == 0
    success_rate = 100;
else
    success_rate = (fixed_bits / injected_bit_errors) * 100;
    if success_rate < 0; success_rate = 0; end
end

report_file = 'simulation_report.txt';
fid = fopen(report_file, 'w');
fprintf(fid, '--- Data Communication Pipeline Report ---\n\n');
fprintf(fid, 'Encoding Scheme: %s\n', encoding_type);
fprintf(fid, 'Input Text: %s\n', text);
fprintf(fid, 'Noise Probability Threshold: %.2f\n\n', noise_prob);

fprintf(fid, '--- Signal Level (Physical Layer) ---\n');
fprintf(fid, 'Total Waveform Samples Transmitted: %d\n', length(signal));
samples_flipped = sum(signal ~= noisy_signal);
fprintf(fid, 'Samples Flipped by Noise: %d\n', samples_flipped);
fprintf(fid, 'Signal Loss Volume (Sample Error Rate): %.2f%%\n\n', (samples_flipped/length(signal))*100);

fprintf(fid, '--- Bit Level (Data Link Layer) ---\n');
fprintf(fid, 'Total Bits Transmitted (w/ Hamming): %d\n', length(hamming_encoded));
fprintf(fid, 'Demodulated Bit Errors Injected: %d\n\n', injected_bit_errors);

fprintf(fid, '--- Error Correction Level (Hamming 7,4) ---\n');
fprintf(fid, 'Blocks Flagged for Corruption: %d\n', error_count);
fprintf(fid, 'Final Remaining Uncorrected Data Errors: %d\n', final_data_errors);
fprintf(fid, 'Hamming Correction Success Rate: %.2f%%\n\n', success_rate);

fprintf(fid, '--- Encoding Scheme Comparison ---\n');
fprintf(fid, 'NRZ Final BER:        %.4f\n', ber_nrz);
fprintf(fid, 'Manchester Final BER: %.4f\n\n', ber_manchester);

fprintf(fid, '--- Final Output ---\n');
fprintf(fid, 'Final Bit Error Rate (BER): %.4f\n', final_data_errors/length(corrected));
fprintf(fid, 'Decoded Text: %s\n', decoded_text);
fclose(fid);


        end
    end

    % Component initialization
    methods (Access = private)

        % Create UIFigure and components
        function createComponents(app)

            % Create UIFigure and hide until all components are created
            app.UIFigure = uifigure('Visible', 'off');
            app.UIFigure.Position = [100 100 850 650];
            app.UIFigure.Name = 'Data Communication Simulator';

            % Create Panel
            app.Panel = uipanel(app.UIFigure);
            app.Panel.Title = 'Control Settings & Metrics';
            app.Panel.FontWeight = 'bold';
            app.Panel.FontSize = 14;
            app.Panel.Position = [10 10 280 630];

            % Create TextInputEditFieldLabel
            app.TextInputEditFieldLabel = uilabel(app.Panel);
            app.TextInputEditFieldLabel.HorizontalAlignment = 'right';
            app.TextInputEditFieldLabel.Position = [15 550 120 22];
            app.TextInputEditFieldLabel.Text = 'Message:';
            app.TextInputEditFieldLabel.FontWeight = 'bold';

            % Create TextInputEditField
            app.TextInputEditField = uieditfield(app.Panel, 'text');
            app.TextInputEditField.Position = [140 550 120 22];

            % Create EncodingDropDownLabel
            app.EncodingDropDownLabel = uilabel(app.Panel);
            app.EncodingDropDownLabel.HorizontalAlignment = 'right';
            app.EncodingDropDownLabel.Position = [15 480 120 22];
            app.EncodingDropDownLabel.Text = 'Line Code:';
            app.EncodingDropDownLabel.FontWeight = 'bold';

            % Create EncodingDropDown
            app.EncodingDropDown = uidropdown(app.Panel);
            app.EncodingDropDown.Items = {'NRZ', 'Manchester'};
            app.EncodingDropDown.Position = [140 480 120 22];
            app.EncodingDropDown.Value = 'NRZ';

            % Create NoiseSliderLabel
            app.NoiseSliderLabel = uilabel(app.Panel);
            app.NoiseSliderLabel.HorizontalAlignment = 'right';
            app.NoiseSliderLabel.Position = [15 410 120 22];
            app.NoiseSliderLabel.Text = 'Noise Probability:';
            app.NoiseSliderLabel.FontWeight = 'bold';

            % Create NoiseSlider
            app.NoiseSlider = uislider(app.Panel);
            app.NoiseSlider.Limits = [0 1];
            app.NoiseSlider.Position = [140 420 120 3];

            % Create Button
            app.Button = uibutton(app.Panel, 'push');
            app.Button.ButtonPushedFcn = createCallbackFcn(app, @ButtonPushed, true);
            app.Button.Position = [50 330 180 40];
            app.Button.Text = 'RUN SIMULATION';
            app.Button.FontWeight = 'bold';
            app.Button.FontSize = 14;
            app.Button.BackgroundColor = [0 0.45 0.74];
            app.Button.FontColor = [1 1 1];

            % Create DecodedOutputEditFieldLabel
            app.DecodedOutputEditFieldLabel = uilabel(app.Panel);
            app.DecodedOutputEditFieldLabel.HorizontalAlignment = 'right';
            app.DecodedOutputEditFieldLabel.Position = [15 200 120 22];
            app.DecodedOutputEditFieldLabel.Text = 'Decoded String:';
            app.DecodedOutputEditFieldLabel.FontWeight = 'bold';

            % Create DecodedOutputEditField
            app.DecodedOutputEditField = uieditfield(app.Panel, 'text');
            app.DecodedOutputEditField.Position = [140 200 120 22];
            app.DecodedOutputEditField.Editable = 'off';

            % Create BEROutputEditFieldLabel
            app.BEROutputEditFieldLabel = uilabel(app.Panel);
            app.BEROutputEditFieldLabel.HorizontalAlignment = 'right';
            app.BEROutputEditFieldLabel.Position = [15 150 120 22];
            app.BEROutputEditFieldLabel.Text = 'Toggled BER:';
            app.BEROutputEditFieldLabel.FontWeight = 'bold';

            % Create BEROutputEditField
            app.BEROutputEditField = uieditfield(app.Panel, 'numeric');
            app.BEROutputEditField.Position = [140 150 120 22];
            app.BEROutputEditField.Editable = 'off';

            % Create ErrorOutputEditFieldLabel
            app.ErrorOutputEditFieldLabel = uilabel(app.Panel);
            app.ErrorOutputEditFieldLabel.HorizontalAlignment = 'right';
            app.ErrorOutputEditFieldLabel.Position = [15 100 120 22];
            app.ErrorOutputEditFieldLabel.Text = 'Corrections:';
            app.ErrorOutputEditFieldLabel.FontWeight = 'bold';

            % Create ErrorOutputEditField
            app.ErrorOutputEditField = uieditfield(app.Panel, 'numeric');
            app.ErrorOutputEditField.Position = [140 100 120 22];
            app.ErrorOutputEditField.Editable = 'off';

            % Create Panel2
            app.Panel2 = uipanel(app.UIFigure);
            app.Panel2.Title = 'Waveform Visualizations';
            app.Panel2.FontWeight = 'bold';
            app.Panel2.FontSize = 14;
            app.Panel2.Position = [300 10 540 630];

            % Create UIAxes
            app.UIAxes = uiaxes(app.Panel2);
            title(app.UIAxes, 'Original Transmission Waveform')
            ylabel(app.UIAxes, 'Amplitude')
            app.UIAxes.Position = [20 420 500 170];
            app.UIAxes.XGrid = 'on';
            app.UIAxes.YGrid = 'on';

            % Create UIAxes2
            app.UIAxes2 = uiaxes(app.Panel2);
            title(app.UIAxes2, 'Corrupted Noise Waveform')
            ylabel(app.UIAxes2, 'Amplitude')
            app.UIAxes2.Position = [20 220 500 170];
            app.UIAxes2.XGrid = 'on';
            app.UIAxes2.YGrid = 'on';

            % Create UIAxes2_2
            app.UIAxes2_2 = uiaxes(app.Panel2);
            title(app.UIAxes2_2, 'Corrected Payload (Demodulated)')
            ylabel(app.UIAxes2_2, 'Amplitude')
            xlabel(app.UIAxes2_2, 'Samples')
            app.UIAxes2_2.Position = [20 20 500 170];
            app.UIAxes2_2.XGrid = 'on';
            app.UIAxes2_2.YGrid = 'on';

            % Show the figure after all components are created
            app.UIFigure.Visible = 'on';
        end
    end

    % App creation and deletion
    methods (Access = public)

        % Construct app
        function app = pipeline

            % Create UIFigure and components
            createComponents(app)

            % Register the app with App Designer
            registerApp(app, app.UIFigure)

            if nargout == 0
                clear app
            end
        end

        % Code that executes before app deletion
        function delete(app)

            % Delete UIFigure when app is deleted
            delete(app.UIFigure)
        end
    end
end
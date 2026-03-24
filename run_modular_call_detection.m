function app = run_modular_call_detection(varargin)
% Entry point for the modular call detection app.
%
% Example:
%   addpath(genpath('modular_call_detection'));
%   app = run_modular_call_detection();
app = CallDetectionApp(varargin{:});
end

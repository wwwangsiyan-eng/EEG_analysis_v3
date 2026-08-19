function filtered = lowpass_gauss(SR, fco, data)
%LOWPASS_GAUSS  Wrapper – delegates to SignalProcessing.lowpass_gauss.
    filtered = SignalProcessing.lowpass_gauss(SR, fco, data);
end


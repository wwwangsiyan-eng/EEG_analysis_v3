function sequence_at_baseline = bring_to_baseline(sequence_data, fs)
%BRING_TO_BASELINE  Wrapper – delegates to SignalProcessing.bring_to_baseline.
    sequence_at_baseline = SignalProcessing.bring_to_baseline(sequence_data, fs);
end
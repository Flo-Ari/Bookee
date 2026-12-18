/// Semantic entry actions; the UI does not depend on the audio plugin.
enum EntryCue { open, category, amount, note, complete }

typedef EntryFeedback = void Function(EntryCue cue);

void silentEntryFeedback(EntryCue cue) {}

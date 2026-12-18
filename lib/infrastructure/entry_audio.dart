import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import '../application/entry_feedback.dart';

/// Bundled, short, dry touch sounds. Audio is never required for saving a bill.
class EntryAudio {
  final _pools=<EntryCue,Future<AudioPool?>>{};
  final _last=<EntryCue,DateTime>{};
  final AudioContext _context=AudioContext(
    android:AudioContextAndroid(
      contentType:AndroidContentType.sonification,
      usageType:AndroidUsageType.assistanceSonification,
      audioFocus:AndroidAudioFocus.none),
    iOS:AudioContextIOS(category:AVAudioSessionCategory.ambient),
  );

  Future<AudioPool?> _load(EntryCue cue)async{
    try{
      return await AudioPool.create(source:AssetSource('sounds/${cue.name}.wav'),
        audioContext:_context,minPlayers:1,maxPlayers:2);
    }catch(_){return null;}
  }

  /// Warm the local assets without playing them.
  void prepare(){
    for(final cue in EntryCue.values){
      _pools.putIfAbsent(cue,()=>_load(cue));
    }
  }

  void play(EntryCue cue){
    final now=DateTime.now(),last=_last[cue];
    // IME repeats and rapid taps should not create a backlog of clicks.
    if(last!=null&&now.difference(last).inMilliseconds<30)return;
    _last[cue]=now;
    unawaited(_play(cue,now));
  }

  Future<void> _play(EntryCue cue,DateTime requested)async{
    try{
      var pool=await _pools.putIfAbsent(cue,()=>_load(cue));
      if(pool==null){
        pool=await _load(cue);
        if(pool!=null)_pools[cue]=Future.value(pool);
      }
      // Avoid playing stale feedback after a slow plugin initialization.
      if(pool!=null&&DateTime.now().difference(requested)<const Duration(milliseconds:450)){
        await pool.start(volume:1.0);
      }
    }catch(_){/* Audio failure must never affect entry or persistence. */}
  }
}

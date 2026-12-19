import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../application/entry_feedback.dart';

/// An injectable playback handle keeps native audio failures out of the ledger.
class EntrySound {
  final Future<void> Function() play;
  final Future<void> Function() dispose;
  const EntrySound(this.play,this.dispose);
}
typedef EntrySoundLoader=Future<EntrySound?> Function(EntryCue cue);

/// Bundled dry sounds, with a prioritized opening cue and recoverable pools.
class EntryAudio {
  final _pools=<EntryCue,Future<EntrySound?>>{};
  final _last=<EntryCue,DateTime>{};
  final _generation=<EntryCue,int>{};
  final EntrySoundLoader? loader;
  final Future<void> Function()? fallback;
  final Duration openLoadTimeout;
  EntryAudio({this.loader,this.fallback,this.openLoadTimeout=const Duration(milliseconds:900)});
  final AudioContext _context=AudioContext(
    android:AudioContextAndroid(
      contentType:AndroidContentType.sonification,
      usageType:AndroidUsageType.assistanceSonification,
      audioFocus:AndroidAudioFocus.none),
    iOS:AudioContextIOS(category:AVAudioSessionCategory.ambient),
  );

  Future<EntrySound?> _load(EntryCue cue)async{
    try{
      if(loader!=null)return await loader!(cue);
      final pool=await AudioPool.create(source:AssetSource('sounds/${cue.name}.wav'),
        audioContext:_context,minPlayers:1,maxPlayers:2);
      return EntrySound(()async{await pool.start(volume:1.0);},pool.dispose);
    }catch(_){return null;}
  }

  Future<EntrySound?> _get(EntryCue cue)=>_pools.putIfAbsent(cue,()=>_load(cue));

  /// Prioritize the open sound; other preloads must not compete with it.
  void prepare(){
    unawaited(_prepare());
  }
  Future<void> _prepare()async{
    try{await _get(EntryCue.open).timeout(openLoadTimeout);}catch(_){}
    for(final cue in EntryCue.values){
      if(cue!=EntryCue.open)_get(cue);
    }
  }

  void _invalidate(EntryCue cue,Future<EntrySound?> pending){
    if(identical(_pools[cue],pending)){
      _pools.remove(cue);
      // Dispose a timed-out pool even if the native initialization finishes later.
      unawaited(pending.then((sound)async{
        try{await sound?.dispose();}catch(_){}
      }));
    }
  }

  Future<void> _fallback()async{
    try{
      if(fallback!=null){await fallback!();}
      else{await SystemSound.play(SystemSoundType.click);}
    }catch(_){}
  }

  Future<void> play(EntryCue cue)async{
    final now=DateTime.now(),last=_last[cue];
    // Never throttle a newly opened editor; throttle only repeat keypad/etc.
    if(cue!=EntryCue.open&&last!=null&&now.difference(last).inMilliseconds<30)return;
    _last[cue]=now;
    final generation=(_generation[cue]??0)+1;
    _generation[cue]=generation;
    final opening=cue==EntryCue.open;
    bool current()=>_generation[cue]==generation;
    for(var attempt=0;attempt<(opening?2:1);attempt++){
      final pending=_get(cue);
      try{
        // Opening an editor must not be silently discarded after 450 ms.
        // Bound initialization instead; recover or use the device's own click.
        final sound=await pending.timeout(opening?openLoadTimeout:const Duration(milliseconds:450));
        if(!current())return;
        if(!opening&&DateTime.now().difference(now)>=const Duration(milliseconds:450))return;
        if(sound==null){_invalidate(cue,pending);continue;}
        if(opening){await sound.play().timeout(openLoadTimeout);}
        else{await sound.play();}
        return;
      }on TimeoutException{
        _invalidate(cue,pending);
        if(opening&&current())await _fallback();
        return;
      }catch(_){
        _invalidate(cue,pending);
        if(!current())return;
      }
    }
    if(opening&&current())await _fallback();
  }
}

function run(argv) {
  if (argv.length) { const ok = send(Number(argv[0])); delay(0.5); return String(ok); }
  $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
  const R = $.NSClassFromString('MRNowPlayingRequest');
  const item = R.localNowPlayingItem;
  if (item.isNil()) return '';
  const info = item.nowPlayingInfo;
  const get = k => { const v = info.valueForKey('kMRMediaRemoteNowPlayingInfo' + k); return v.isNil() ? '' : v.js; };
  return [get('Title'), get('Artist'), Number(get('PlaybackRate')) > 0 ? 'playing' : 'paused'].join('\n');
}

function send(code) {
  $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
  ObjC.bindFunction('MRMediaRemoteSendCommand', ['bool', ['int', 'id']]);
  return $.MRMediaRemoteSendCommand(code, $());
}

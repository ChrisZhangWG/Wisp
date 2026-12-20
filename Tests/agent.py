"""Run with python3 Tests/agent.py /path/to/ResNet.pdf (arXiv 1512.03385)."""
import hashlib, json, os, pathlib, subprocess, sys, tempfile, statistics, time
pdf = pathlib.Path(sys.argv[1]).resolve()
binary = pathlib.Path(__file__).resolve().parents[1] / 'Folio.app/Contents/MacOS/Folio'
digest = lambda: hashlib.sha256(pdf.read_bytes()).hexdigest()
before = digest()
print('PDF SHA256', before)
with tempfile.TemporaryDirectory() as tmp:
    env = dict(os.environ, FOLIO_TEST=tmp)
    server = subprocess.Popen([binary, '--mcp', pdf], env=env, stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, text=True)
    def rpc(method, params=None, ident=1):
        message = dict(jsonrpc='2.0', method=method, params=params or {})
        if ident is not None:
            message['id'] = ident
        print(json.dumps(message), file=server.stdin, flush=True)
        if ident is not None:
            reply = json.loads(server.stdout.readline())
            assert reply['id'] == ident
            return reply['result']
    def call(name, error=False, **args):
        result = rpc('tools/call',dict(name=name,arguments=args))
        assert bool(result.get('isError')) == error, result
        if not error:
            return json.loads(result['content'][0]['text'])
    print(rpc('initialize',dict(protocolVersion='2025-06-18')))
    rpc('notifications/initialized', ident=None)
    assert len(rpc('tools/list')['tools']) == 10
    assert call('get_document')['pages'] == 12
    assert call('search',query='residual')['pages']
    args = dict(page=1,quote='Deeper neural networks are more difficult to train.')
    assert args['quote'] in call('get_page',page=1)['text']
    assert call('verify_quote',**args)['quote'] == args['quote']
    call('get_page', True, page=0)
    call('get_page', True, page=1, path='other.pdf')
    for q in ['residual', 'This is a fabricated quote.']:
        call('highlight', True, page=1,quote=q)
    for i, action in enumerate(['highlight','underline','add_text'],1):
        assert call(action,**args,note='Check this.')['pending'] == i
    assert len(call('list_pending')['pending']) == 3
    assert call('undo_pending')['pending'] == 2
    assert not call('get_annotations')['marks']
    server.stdin.close()
    assert server.wait(timeout=5) == 0
    print('All 10 tools passed. CLI process start through verified quote and exit, ms')
    times = []
    for i in range(7):
        start = time.perf_counter()
        output = subprocess.check_output([binary,'--cli',pdf,'verify_quote',json.dumps(args)],env=env)
        times.append(round((time.perf_counter()-start)*1000,1))
        assert json.loads(output)['quote'] == args['quote']
    print(times, 'median', statistics.median(times))
    assert digest() == before

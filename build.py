import base64,pathlib
s=pathlib.Path(__file__).parent/'src'
h=(s/'page.html').read_text().replace('__FONT__',base64.b64encode((s/'font.woff2').read_bytes()).decode()).replace('__RULES__',(s/'rules.js').read_text())
(s.parent/'index.html').write_text(h);print(len(h))

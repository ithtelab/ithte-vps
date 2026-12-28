#!/usr/bin/env python3
"""Independent offline regression checks; never run a real system-mutating command.
Uses Python standard library only, as a developer test dependency.
"""
import hashlib, os, pathlib, re, shutil, subprocess, tempfile, unicodedata
from collections import Counter
ROOT = pathlib.Path(__file__).resolve().parents[1]
PASS = FAIL = 0

def check(name, condition):
    global PASS, FAIL
    if condition: PASS += 1; print('PASS', name, flush=True)
    else: FAIL += 1; print('FAIL', name, flush=True)

def run(*args, data='', extra=None, cwd=ROOT):
    env = os.environ.copy()
    for k in list(env):
        if k.startswith('VPSDAZI_') or k in ('CATALOG_FILE','LOCKS_FILE','NO_COLOR','COLUMNS'): env.pop(k)
    env.update(TERM='dumb', NO_COLOR='1', LC_ALL='C.UTF-8')
    if extra: env.update(extra)
    return subprocess.run(args, input=data, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, cwd=cwd, env=env, timeout=60)

def width(s):
    return sum(0 if unicodedata.combining(c) or unicodedata.category(c).startswith('C') else 2 if unicodedata.east_asian_width(c) in ('W','F') else 1 for c in s)

with tempfile.TemporaryDirectory(prefix='vpsdazi-v210-') as temp:
    t=pathlib.Path(temp)
    fixture=ROOT/'tests/fixtures/debian13-new'
    env={'VPSDAZI_TEST_MODE':'1','VPSDAZI_FIXTURE_DIR':str(fixture),'VPSDAZI_STATE_DIR':str(t/'state')}
    for path in [ROOT/'bin/vp',ROOT/'bin/vpsdazi',ROOT/'install.sh',*ROOT.glob('core/*.sh'),*ROOT.glob('scripts/*.sh'),*ROOT.glob('tests/*.sh')]:
        check('Bash syntax '+str(path.relative_to(ROOT)),run('bash','-n',str(path)).returncode==0)
    rows=[l.split('\t') for l in (ROOT/'catalog/tools.tsv').read_text().splitlines() if l and not l.startswith('#')]
    contract=[l.split('\t') for l in (ROOT/'tests/fixtures/catalog.tsv').read_text().splitlines() if l and not l.startswith('#')]
    check('catalogue rows / unique IDs / 22 fields',
          len(rows)==len(contract)==len({r[0] for r in rows}) and all(len(r)==22 and all(r) for r in rows))
    check('catalogue categories, types, permissions and priorities',
          sorted([r[0],r[1],r[14],r[15],r[18]] for r in rows)==sorted(c[:5] for c in contract))
    locks=[l.split('\t') for l in (ROOT/'catalog/locks.tsv').read_text().splitlines() if l and not l.startswith('#')]
    images=[row for row in locks if row[1]=='image']
    check('container images have pinned versions and multi-architecture SHA-256 digests',
          sorted(r[0] for r in images)==['docker-volume-backup','gatus']
          and all(r[9]=='any' and re.fullmatch(r'v[0-9]+\.[0-9]+\.[0-9]+',r[3])
                  and r[4].endswith(':'+r[3]) and re.fullmatch('[0-9a-f]{64}',r[5]) for r in images))
    check('sui in catalogue restricted panel',any(r[0]=='sui' and r[1]=='06' and r[15]=='restricted' for r in rows))
    version=re.search(r'^VPSDAZI_VERSION="([0-9]+\.[0-9]+\.[0-9]+)"$',(ROOT/'bin/vpsdazi').read_text(),re.M)[1]
    check('independent version',run('bash','bin/vp','--version').stdout.strip()=='iThte VPS '+version)
    for w in (40,60,80):
        for mode, cmd, data in [('home',[], '0\n'),('toolbox',['toolbox'],''),('plan',['check','--plan'],'')]:
            result=run('bash','bin/vpsdazi',*cmd,data=data,extra={**env,'COLUMNS':str(w)})
            s=result.stdout
            over=[l for l in s.splitlines() if width(l)>w]
            check(f'{mode} {w} columns / no ANSI / exit 0',result.returncode==0 and not over and '\x1b' not in s)
            if over: print('  overflowing:', over)
            if mode=='home': check(f'home {w} three entries',all(x in s for x in ['[1]  VPS 新机一条龙优化','[2]  VPS 常用脚本大合集','[3]  VPS 日常运维命令集','[0] 退出']))
            if mode=='toolbox':
                check(f'toolbox {w} stable slots',all(f'[{i}]' in s for i in range(1,19)))
                check(f'toolbox {w} library keys',all(key in s for key in ('[F] 收藏','[R] 最近','[S] 搜索')))
    # Compare the rendered entries, including their shortcut numbers. A tool may
    # appear on the first page and in its group, but never twice in a group.
    names={r[0]:r[2] for r in rows}
    categories=[('01',),('02','03'),('04',),('05',),('06',),('07',),('08',),('09',)]
    for group, cats in enumerate(categories,11):
        expected=[names[id]+(' · 快捷 '+key if key!='-' else '')
                  for id,cat,_,status,_,key in contract if cat in cats and status!='disabled']
        result=run('bash','bin/vpsdazi','toolbox',str(group),extra={**env,'COLUMNS':'100'})
        items=re.findall(r'^[ \t]*\[(\d+)\] ([^\n]+?) — ',result.stdout,re.M)
        check(f'group {group} complete, numbered once, correct shortcuts',
              result.returncode==0 and [int(n) for n,_ in items]==list(range(1,len(expected)+1))
              and Counter(name for _,name in items)==Counter(expected))
    result=run('bash','bin/vpsdazi',data='2\n01\n0\n0\n',extra=env)
    check('numeric input 01 accepted / non-tty refusal and return',result.returncode==0 and ('不是交互终端' in result.stdout or '非交互终端，只打印不进菜单' in result.stdout) and '[10] acme.sh' in result.stdout)
    result=run('bash','bin/vpsdazi','check',extra=env)
    check('non-PTY wizard refuses write',result.returncode!=0 and '没有交互终端' in result.stdout)
    for id in ('tcpquality','nodequality','tcpfit','warp','unlock-media','netquality','hardwarequality','yabs','ecs','docker','caddy','nezha','ddns','restic','rclone','acme','sui',
               'lazydocker','dockcheck','gatus','docker-volume-backup','tmux','btop','lnav','nethogs'):
        result=run('bash','bin/vpsdazi','run',id,extra=env)
        check('open tool non-tty refusal '+id,result.returncode==2 and '交互终端' in result.stdout)
    check('catalogue open statuses',all(r[15]=='restricted' for r in rows if r[0] in ('tcpquality','nodequality','tcpfit','warp','unlock-media','netquality','hardwarequality','yabs','ecs','docker','caddy','nezha','ddns','restic','rclone','sui')) and all(r[15]=='enabled' for r in rows if r[0] in ('ssh-key','fail2ban')) and all(r[15]=='reviewed' for r in rows if r[0]=='acme'))
    check('no held statuses left',not any(r[15] in ('reference','reviewed-closed') for r in rows))
    for id in ('dd-reinstall','kernel-change'):
        check('danger excluded '+id,run('bash','bin/vpsdazi','run',id,extra=env).returncode==2)
    # Use a temporary prefix. Production also requires root with a custom prefix.
    src=t/'source'; shutil.copytree(ROOT,src,ignore=shutil.ignore_patterns('.git','__pycache__'))
    # Embedded MANIFEST is regenerated by the release coordinator; fill a
    # fresh one into the copy so this checks install logic, not manifest age.
    manifest='\n'.join(l for l in run('bash','scripts/gen-manifest.sh',str(src)).stdout.splitlines() if re.fullmatch(r'\S+ [0-9a-f]{64}',l))
    lines=(src/'install.sh').read_text().splitlines()
    filled=[]; skipping=False
    for line in lines:
        if line=='__MANIFEST_BEGIN__':
            filled.append(line); filled.extend(manifest.splitlines()); skipping=True; continue
        if line=='__MANIFEST_END__':
            skipping=False
        if not skipping: filled.append(line)
    (src/'install.sh').write_text('\n'.join(filled)+'\n')
    instenv={'VPSDAZI_INSTALL_PREFIX':str(t/'prefix')}
    result=run('bash','install.sh','--local','--no-run',cwd=src,extra=instenv)
    if os.geteuid()!=0:
        check('prefix cannot bypass root',result.returncode==1 and 'sudo -i' in result.stdout and not (t/'prefix').exists())
        instenv.update(VPSDAZI_TEST_MODE='1',VPSDAZI_STATE_DIR=str(t/'state'))
        result=run('bash','install.sh','--local','--no-run',cwd=src,extra=instenv)
    check('local install',result.returncode==0)
    print(result.stdout,end='')
    binary=t/'prefix/bin/vp'
    check('installed version',binary.is_symlink() and os.access(binary,os.X_OK) and run(str(binary),'--version').stdout.strip()=='iThte VPS '+version)
    result=run('bash','install.sh','--local','--no-run',cwd=src,extra=instenv)
    check('idempotent same version',result.returncode==0 and '已是当前版本' in result.stdout)
    current=t/'prefix/lib/ithte-vps/current'
    old=os.readlink(current) if current.is_symlink() else None
    p=src/'core/ui.sh'; p.write_text(p.read_text()+'\n# deliberately corrupted\n')
    result=run('bash','install.sh','--local','--no-run',cwd=src,extra=instenv)
    check('tampered source refused, current preserved',result.returncode!=0 and 'sha256' in result.stdout and current.is_symlink() and os.readlink(current)==old)
    _inst=(ROOT/'install.sh').read_text()
    pin=re.search(r'VPSDAZI_PIN_COMMIT="([0-9a-f]{40})"',_inst)
    # Release gate (scripts/check-release.sh) requires a real 40-hex pin;
    # a local unpublished candidate must say so explicitly and refuse
    # remote install, never fake a SHA.
    check('pinned commit is 40 hex or explicitly unpublished with refusal guard',
          pin is not None or ('VPSDAZI_PIN_COMMIT="UNPUBLISHED"' in _inst and '固定提交号尚未填入' in _inst))
    result=run('bash','bin/vpsdazi','update',extra=env)
    check('source update points only to this repository',result.returncode==2 and 'https://github.com/ithtelab/ithte-vps' in result.stdout and '不会自动更新' in result.stdout and 'johnnyliat' not in result.stdout)
print(f'Focused offline checks: {PASS} passed / {FAIL} failed')
raise SystemExit(bool(FAIL))

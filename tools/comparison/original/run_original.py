#!/usr/bin/env python3
# runs inside kwin virtual session: Xephyr + openomf, executes steps from steps.json
import subprocess, time, json, os, sys
D = os.environ.get('OMF_SCRATCH', os.path.expanduser('~/.hermes/cache/scratch/openomf')); os.chdir(D)
out = sys.argv[2] if len(sys.argv) > 2 else 'cap'; os.makedirs(out, exist_ok=True)
env = dict(os.environ, DISPLAY=':77', XDG_DATA_HOME=D+'/xdg/data', XDG_CONFIG_HOME=D+'/xdg/config', SDL_AUDIODRIVER='dummy')
xe = subprocess.Popen(['Xephyr', ':77', '-screen', '640x400', '-ac', '-br', '-noreset'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(3)
extra = json.load(open(sys.argv[1])).get('args', [])
g = subprocess.Popen(['nice', '-n', '19', 'squashfs-root/usr/bin/openomf', '--log-level=DEBUG'] + extra, env=env, stdout=open('game.log', 'w'), stderr=subprocess.STDOUT)
rec = None; t0 = time.time()
def key(k, hold=0.12):
    subprocess.run(['xdotool', 'keydown', k], env=env); time.sleep(hold); subprocess.run(['xdotool', 'keyup', k], env=env)
def shot(n):
    subprocess.run(['nice','-n','19','ffmpeg', '-y', '-loglevel', 'error', '-f', 'x11grab', '-video_size','640x400','-i', ':77', '-frames:v', '1', f'{out}/{n}.png'], env=env)
def run():
  for st in json.load(open(sys.argv[1]))['steps']:
      c = st[0]
      if c == 'sleep': time.sleep(st[1])
      elif c == 'key': key(st[1], st[2] if len(st) > 2 else 0.12); time.sleep(0.15)
      elif c == 'keys':
          for k in st[1]: key(k); time.sleep(0.25)
      elif c == 'shot': shot(st[1])
      elif c == 'down': subprocess.run(['xdotool', 'keydown', st[1]], env=env)
      elif c == 'up': subprocess.run(['xdotool', 'keyup', st[1]], env=env)
      elif c == 'rec': rec = subprocess.Popen(['nice','-n','19','ffmpeg', '-y', '-loglevel', 'error', '-f', 'x11grab', '-framerate', '30','-video_size','640x400','-i', ':77', '-c:v','libx264','-preset','ultrafast','-crf','12', f'{out}/{st[1]}.mkv'], env=env, stdin=subprocess.PIPE)
      elif c == 'stop': rec.stdin.write(b'q'); rec.stdin.flush(); rec.wait()
      elif c == 'log': open(f'{out}/log.txt','a').write(f'{time.time()-t0:.2f} {st[1]}\n')
try:
    run()
finally:
    g.kill(); xe.kill()
    subprocess.run(['pkill', '-x', 'openomf'])

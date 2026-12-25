# builds the --dev-keys string reproducing driver steps (steps3.json timeline) at 30 fps from frame START
import sys
START=int(sys.argv[1]) if len(sys.argv)>1 else 300
o={"walk_fwd":6.0,"walk_back":8.34,"jab":10.68,"kick":13.29,"crouch":15.9,"jump":18.44,"fwd_punch":21.45,"fwd_kick":24.09,"P656":26.75,"P525":29.91,"K":33.07}
def f(name,dt=0): return START+int((o[name]+dt)*30)
k=[]
def add(fr,a,h): k.append(f"{fr}:{a}:{h}")
add(f("walk_fwd"),"p1_right",24); add(f("walk_back"),"p1_left",24)
add(f("jab"),"p1_punch",4); add(f("kick"),"p1_kick",4); add(f("crouch"),"p1_down",30); add(f("jump"),"p1_up",4)
add(f("fwd_punch"),"p1_right",8); add(f("fwd_punch")+3,"p1_punch",4)
add(f("fwd_kick"),"p1_right",8); add(f("fwd_kick")+3,"p1_kick",4)
a=f("P656"); add(a,"p1_right",4); add(a+8,"p1_right",12); add(a+9,"p1_punch",4)
a=f("P525"); add(a,"p1_down",4); add(a+8,"p1_down",12); add(a+9,"p1_punch",4)
a=f("K"); add(a,"p1_right",12); add(a+9,"p1_kick",4)
print(",".join(k))

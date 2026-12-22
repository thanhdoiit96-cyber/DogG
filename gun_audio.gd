extends RefCounted

# Bass frequency, body decay, crack, reflection gain, bolt return delay.
const VOICES={
	"pistol":[142,0.038,1.05,0.13,0.042],
	"smg":[116,0.031,0.91,0.11,0.032],
	"rifle":[96,0.052,1.35,0.19,0.053],
	"shotgun":[67,0.084,0.84,0.23,0.118],
	"sniper":[74,0.096,1.6,0.29,0.166],
	"suppressed":[124,0.029,0.10,0.032,0.052]
}
const RATE=44100
static var samples={}

static func bank():
	if samples.is_empty():
		for key in VOICES: samples[key]=render_voice(key,VOICES[key])
	return samples

static func render_voice(key,voice):
	var rng=RandomNumberGenerator.new()
	rng.seed=key.hash()
	var wave=AudioStreamWAV.new()
	wave.mix_rate=RATE
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	var size=int(RATE*(0.38+voice[1]*5))
	var data=PackedByteArray()
	data.resize(size*2)
	var reflections=PackedFloat32Array()
	reflections.resize(size)
	var bass=0.0
	var mid=0.0
	var air=0.0
	var phase=0.0
	var quiet=key=="suppressed"
	for i in size:
		var t=float(i)/RATE
		var noise=rng.randf_range(-1,1)
		bass=lerpf(bass,noise,0.035)
		mid=lerpf(mid,noise,0.25)
		air=lerpf(air,noise,0.72)
		phase+=TAU*voice[0]*(1+1.9*exp(-t*97))/RATE
		var crack=(air-mid)*voice[2]*3.6*exp(-t*125)
		var body=(sin(phase)*0.56+bass*3.2+(mid-bass)*(0.33 if quiet else 1.38))*exp(-t/voice[1])
		var bolt=t-voice[4]
		var action=(noise*0.24+sin(bolt*10400)*0.12)*exp(-bolt*202) if bolt>=0 else 0.0
		var dry=tanh(crack+body+action)
		# Diffuse, filtered returns from several surfaces, with a short outdoor tail.
		reflections[i]=dry*0.41+(reflections[i-1]*0.59 if i>0 else 0.0)
		var echo=0.0
		for delay in [1287,2871,4513,7659]:
			if i>=delay: echo+=reflections[i-delay]
		var tail=(mid-bass)*exp(-t*7.8)*smoothstep(0.008,0.048,t)
		var mix=dry+voice[3]*(echo+tail*1.7)
		data.encode_s16(i*2,roundi(tanh(mix*1.3)*30400*minf(1.0,(size-i)/600.0)))
	wave.data=data
	return wave

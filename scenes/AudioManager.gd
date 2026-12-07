extends Node

class_name AudioManager

var music_player: AudioStreamPlayer = null
var sound_players: Array = []

func _ready():
    music_player = get_node_or_null("MusicPlayer")
    if music_player == null:
        music_player = AudioStreamPlayer.new()
        music_player.name = "MusicPlayer"
        add_child(music_player)
    var sp = get_node_or_null("SoundPlayers")
    if sp == null:
        sp = Node.new()
        sp.name = "SoundPlayers"
        add_child(sp)
        for i in range(8):
            var pl = AudioStreamPlayer.new()
            sp.add_child(pl)
    sound_players = sp.get_children()

static var _instance: AudioManager = null

static func _get_instance() -> AudioManager:
    if _instance == null or not is_instance_valid(_instance):
        _instance = AudioManager.new()
        _instance.name = "AudioManager"
        var tree = Engine.get_main_loop() as SceneTree
        if tree and tree.root:
            tree.root.call_deferred("add_child", _instance)
    return _instance

var current_music: String = ""
var sound_queue: Array = []

# Simple generated sound definitions
const SOUNDS = {
    "tower_fire": { "type": "square", "freq": 440, "duration": 0.1 },
    "tower_place": { "type": "sine", "freq": 523, "duration": 0.2 },
    "tower_sell": { "type": "sine", "freq": 392, "duration": 0.3 },
    "wave_start": { "type": "square", "freq": 659, "duration": 0.5 },
    "ability_use": { "type": "saw", "freq": 784, "duration": 0.4 },
    "error": { "type": "noise", "freq": 200, "duration": 0.3 },
    "victory": { "type": "sine", "freq": [523, 659, 784, 1047], "duration": 1.0 },
    "defeat": { "type": "sine", "freq": 220, "duration": 1.0 }
}

static func play_music(track: String):
    _get_instance().call_deferred("_play_music", track)

static func play_sound(sound: String):
    _get_instance().call_deferred("_play_sound", sound)

func _play_music(track: String):
    if music_player == null:
        _ready()
    if current_music == track:
        return
    
    current_music = track
    
    # Simple generated background music
    var stream = AudioStreamGenerator.new()
    stream.mix_rate = 44100
    stream.buffer_length = 0.1
    
    music_player.stream = stream
    music_player.play()

func _play_sound(sound: String):
    if music_player == null:
        _ready()
    if sound not in SOUNDS:
        return
    
    var sound_def = SOUNDS[sound]
    var available_player = null
    
    # Find available sound player
    for player in sound_players:
        if not player.playing:
            available_player = player
            break
    
    if available_player:
        var stream = _generate_sound_stream(sound_def)
        available_player.stream = stream
        available_player.play()

func _generate_sound_stream(sound_def: Dictionary) -> AudioStream:
    var generator = AudioStreamGenerator.new()
    generator.mix_rate = 44100
    
    # Create a simple tone
    var sample_count = int(generator.mix_rate * sound_def.duration)
    var samples = PackedVector2Array()
    
    var freq = sound_def.freq
    if freq is Array:
        # Multiple frequencies for a chord
        for i in range(sample_count):
            var t = float(i) / generator.mix_rate
            var sample = 0.0
            
            for f in freq:
                sample += sin(t * f * 2 * PI) * 0.2
            
            # Apply envelope
            var envelope = 1.0
            if t < 0.1:
                envelope = t / 0.1
            elif t > sound_def.duration - 0.1:
                envelope = (sound_def.duration - t) / 0.1
            
            samples.append(Vector2(sample * envelope, sample * envelope))
    else:
        # Single frequency
        for i in range(sample_count):
            var t = float(i) / generator.mix_rate
            
            var sample = 0.0
            match sound_def.type:
                "sine":
                    sample = sin(t * freq * 2 * PI)
                "square":
                    sample = 1.0 if sin(t * freq * 2 * PI) > 0 else -1.0
                "saw":
                    sample = 2.0 * (t * freq - floor(0.5 + t * freq))
                "noise":
                    sample = randf_range(-1, 1)
            
            # Apply envelope
            var envelope = 1.0
            if t < 0.1:
                envelope = t / 0.1
            elif t > sound_def.duration - 0.1:
                envelope = (sound_def.duration - t) / 0.1
            
            samples.append(Vector2(sample * envelope, sample * envelope))
    
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = 44100
    stream.stereo = true
    
    # Create a simple placeholder
    return stream

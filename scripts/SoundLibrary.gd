extends Node

class_name SoundLibrary

# Predefined sound effects using AudioStreamWAV
static func create_sine_wave(frequency: float, duration: float) -> AudioStreamWAV:
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = 44100
    stream.stereo = true
    
    # Generate simple sine wave
    var sample_count = int(stream.mix_rate * duration)
    var data = PackedByteArray()
    
    for i in range(sample_count):
        var t = float(i) / stream.mix_rate
        var sample = sin(t * frequency * 2 * PI)
        
        # Apply envelope
        var envelope = 1.0
        if t < 0.05:
            envelope = t / 0.05
        elif t > duration - 0.05:
            envelope = (duration - t) / 0.05
        
        sample *= envelope
        
        # Convert to 16-bit PCM
        var pcm = int(sample * 32767)
        data.append(pcm & 0xFF)
        data.append((pcm >> 8) & 0xFF)
        data.append(pcm & 0xFF)
        data.append((pcm >> 8) & 0xFF)  # Stereo: same for both channels
    
    stream.data = data
    return stream

static func create_square_wave(frequency: float, duration: float) -> AudioStreamWAV:
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = 44100
    stream.stereo = true
    
    var sample_count = int(stream.mix_rate * duration)
    var data = PackedByteArray()
    
    for i in range(sample_count):
        var t = float(i) / stream.mix_rate
        var sample = 1.0 if sin(t * frequency * 2 * PI) > 0 else -1.0
        
        var envelope = 1.0
        if t < 0.05:
            envelope = t / 0.05
        elif t > duration - 0.05:
            envelope = (duration - t) / 0.05
        
        sample *= envelope
        
        var pcm = int(sample * 32767)
        data.append(pcm & 0xFF)
        data.append((pcm >> 8) & 0xFF)
        data.append(pcm & 0xFF)
        data.append((pcm >> 8) & 0xFF)
    
    stream.data = data
    return stream

static func create_chord(frequencies: Array, duration: float) -> AudioStreamWAV:
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = 44100
    stream.stereo = true
    
    var sample_count = int(stream.mix_rate * duration)
    var data = PackedByteArray()
    
    for i in range(sample_count):
        var t = float(i) / stream.mix_rate
        var sample = 0.0
        
        for freq in frequencies:
            sample += sin(t * freq * 2 * PI) * (1.0 / frequencies.size())
        
        var envelope = 1.0
        if t < 0.1:
            envelope = t / 0.1
        elif t > duration - 0.1:
            envelope = (duration - t) / 0.1
        
        sample *= envelope
        
        var pcm = int(sample * 32767)
        data.append(pcm & 0xFF)
        data.append((pcm >> 8) & 0xFF)
        data.append(pcm & 0xFF)
        data.append((pcm >> 8) & 0xFF)
    
    stream.data = data
    return stream

from faster_whisper import WhisperModel, BatchedInferencePipeline
from faster_whisper.audio import decode_audio

model = WhisperModel("large-v3-turbo", device="cuda", compute_type="float16")
pipeline = BatchedInferencePipeline(model=model)

audio_path = "/home/shd/tmp/voice.wav"
audio = decode_audio(audio_path, sampling_rate=model.feature_extractor.sampling_rate)

# Restrict detection strictly to Russian or English
_, _, all_probs = model.detect_language(audio)
ru_en_probs = {lang: prob for lang, prob in all_probs if lang in ("ru", "en")}
detected_lang = max(ru_en_probs, key=ru_en_probs.get)

segments, info = pipeline.transcribe(
    audio,
    language=detected_lang,
    batch_size=16,
    vad_filter=True,
    condition_on_previous_text=False,
)

for segment in segments:
    print(segment.text)

from transformers import AutoModel

MODEL_NAME = "ai-sage/GigaAM-v4"
AUDIO_PATH = "/home/shd/tmp/voice.wav"

# Load GigaAM-v4 RNN-T on NVIDIA GPU
model = AutoModel.from_pretrained(
    MODEL_NAME,
    revision="rnnt",
    trust_remote_code=True,
    device="cuda",
    fp16_encoder=True,
).eval()

# Transcribe (use transcribe_longform for audio longer than 30 seconds)
result = model.transcribe_longform(AUDIO_PATH)

# Print formatted transcription
print(result["e2e"].text)

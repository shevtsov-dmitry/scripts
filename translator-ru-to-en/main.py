#!/usr/bin/env python3

import argparse
import re
import sys
from pathlib import Path

import torch
from transformers import (
    AutoModel,
    AutoTokenizer,
    AutoModelForSeq2SeqLM,
)


MODEL_NAME = "Helsinki-NLP/opus-mt-ru-en"
WHISPER_MODEL = "ai-sage/GigaAM-v4"

MAX_INPUT_TOKENS = 450

AUDIO_EXTENSIONS = {
    ".opus",
    ".ogg",
    ".mp3",
    ".wav",
    ".m4a",
    ".flac",
    ".aac",
    ".wma",
    ".webm",
}


def transcribe_audio(input_path):
    """Transcribe Russian audio using GigaAM-v4."""

    print(f"\nLoading transcription model: {WHISPER_MODEL}")

    whisper = AutoModel.from_pretrained(
        WHISPER_MODEL,
        revision="rnnt",
        trust_remote_code=True,
        device="cuda",
        fp16_encoder=True,
    ).eval()

    print("Transcribing audio...")

    result = whisper.transcribe_longform(str(input_path))

    transcription = result["e2e"].text.strip()

    del whisper
    torch.cuda.empty_cache()

    print("\n" + transcription)

    print("\nDetected language: Russian")
    print("Transcription completed.")

    return transcription


def split_into_chunks(text, tokenizer, max_tokens):
    """Split text into chunks that fit within the model's input limit."""

    token_ids = tokenizer.encode(text, add_special_tokens=False)

    chunks = []

    for i in range(0, len(token_ids), max_tokens):
        chunk_ids = token_ids[i : i + max_tokens]

        chunks.append(
            tokenizer.decode(
                chunk_ids, skip_special_tokens=True, clean_up_tokenization_spaces=True
            )
        )

    return chunks


def translate_block(text, tokenizer, model, device):
    """Translate a text block, splitting it if necessary."""

    chunks = split_into_chunks(text, tokenizer, MAX_INPUT_TOKENS)

    translated = []

    for chunk in chunks:
        if not chunk.strip():
            translated.append(chunk)
            continue

        inputs = tokenizer(
            chunk, return_tensors="pt", truncation=True, max_length=MAX_INPUT_TOKENS
        )

        inputs = {key: value.to(device) for key, value in inputs.items()}

        with torch.inference_mode():
            output_ids = model.generate(
                **inputs, num_beams=4, max_new_tokens=512, early_stopping=True
            )

        result = tokenizer.decode(output_ids[0], skip_special_tokens=True)

        translated.append(result)

    return " ".join(translated)


def translate_text(text, tokenizer, model, device):
    """Translate text while preserving paragraph separators."""

    parts = re.split(r"(\r\n[ \t]*\r\n+|\n[ \t]*\n+|\r[ \t]*\r+)", text)

    translated_parts = []

    total = sum(1 for part in parts if part.strip())
    completed = 0

    for part in parts:
        if not part.strip():
            translated_parts.append(part)
            continue

        leading = part[: len(part) - len(part.lstrip())]
        trailing = part[len(part.rstrip()) :]
        content = part.strip()

        result = translate_block(content, tokenizer, model, device)

        translated_parts.append(leading + result + trailing)

        completed += 1

        print(f"\rTranslating: {completed}/{total} paragraphs", end="", flush=True)

    if total:
        print()

    return "".join(translated_parts)


def main():
    parser = argparse.ArgumentParser(
        description="Translate Russian text or audio into English."
    )

    parser.add_argument(
        "file", type=Path, help="Input file (TXT, MD, OPUS, OGG, MP3, WAV, etc.)"
    )

    args = parser.parse_args()
    input_path = args.file

    if not input_path.is_file():
        sys.exit(f"Error: File not found: {input_path}")

    if not torch.cuda.is_available():
        sys.exit("Error: CUDA is not available. Install a CUDA-enabled PyTorch build.")

    device = torch.device("cuda")

    print(f"GPU: {torch.cuda.get_device_name(0)}")
    print(f"CUDA: {torch.version.cuda}")

    # Audio or text input.
    if input_path.suffix.lower() in AUDIO_EXTENSIONS:
        original_text = transcribe_audio(input_path)

        output_path = input_path.with_name(f"{input_path.stem}(EN).txt")

    else:
        try:
            with open(input_path, "r", encoding="utf-8-sig", newline="") as file:
                original_text = file.read()

        except UnicodeDecodeError:
            sys.exit("Error: Input file is not valid UTF-8 text.")

        output_path = input_path.with_name(f"{input_path.stem}(EN){input_path.suffix}")

    if not original_text.strip():
        sys.exit("Error: Input is empty.")

    # Free cached GPU memory before loading translation model.
    torch.cuda.empty_cache()
    torch.cuda.reset_peak_memory_stats()

    print(f"\nLoading translation model: {MODEL_NAME}")

    local_model_path = Path(__file__).resolve().parent / "models" / "opus-mt-ru-en"
    model_source = local_model_path if local_model_path.is_dir() else MODEL_NAME

    print(f"\nLoading translation model: {model_source}")

    tokenizer = AutoTokenizer.from_pretrained(model_source)
    model = AutoModelForSeq2SeqLM.from_pretrained(
        model_source,
        dtype=torch.float16,
        use_safetensors=True,
    )

    model.to(device)
    model.eval()

    print("Translation model loaded successfully.")
    print(f"VRAM allocated: {torch.cuda.memory_allocated() / 1024**3:.2f} GB")

    print(f"\nInput:  {input_path}")
    print(f"Output: {output_path}\n")

    translated_text = translate_text(original_text, tokenizer, model, device)

    with open(output_path, "w", encoding="utf-8", newline="") as file:
        file.write(translated_text)

    print("\nTranslation completed!")
    print(f"Saved: {output_path}")

    print(f"Peak VRAM: {torch.cuda.max_memory_allocated() / 1024**3:.2f} GB")


if __name__ == "__main__":
    main()

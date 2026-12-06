#!/usr/bin/env python3
import argparse
import os
import sys

# Keep each model's cost note beside its model ID.
MODELS = {
    "openai/gpt-6-luna": "cheap",  # cheap
    "GigaChat/GigaChat-4-708B-A41": "free",  # free
    "openai/gpt-6.1-sol": "expensive",  # expensive
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--list-models", action="store_true")
    parser.add_argument("prompt_file", nargs="?")
    parser.add_argument("model", nargs="?")
    args = parser.parse_args()

    if args.list_models:
        for model, category in MODELS.items():
            print(f"{model}\t{category}")
        return 0

    if not args.prompt_file or not args.model:
        parser.error("provide a prompt file and model, or use --list-models")

    if args.model not in MODELS:
        print(f"Error: unknown model: {args.model}", file=sys.stderr)
        return 1

    try:
        with open(args.prompt_file, "r", encoding="utf-8") as file:
            prompt_text = file.read().strip()
    except OSError as exc:
        print(f"Error reading prompt file: {exc}", file=sys.stderr)
        return 1

    if not prompt_text:
        print("Error: the request is empty.", file=sys.stderr)
        return 1

    api_key = os.environ.get("CLOUD_RU_API_KEY")
    if not api_key:
        print(
            "Error: CLOUD_RU_API_KEY environment variable is not set.", file=sys.stderr
        )
        return 1

    try:
        from openai import OpenAI

        client = OpenAI(
            api_key=api_key,
            base_url="https://foundation-models.api.cloud.ru/v1",
        )

        response = client.chat.completions.create(
            model=args.model,
            max_tokens=128_000,
            temperature=0.5,
            presence_penalty=0,
            top_p=0.95,
            messages=[{"role": "user", "content": prompt_text}],
        )
    except Exception as exc:
        print(f"Error calling the AI API: {exc}", file=sys.stderr)
        return 1

    print(response.choices[0].message.content or "", end="", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())

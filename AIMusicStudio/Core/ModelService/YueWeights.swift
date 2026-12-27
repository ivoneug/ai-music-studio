// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

enum YueWeights {
    static let base = "https://huggingface.co/Serveurperso/YuE2-GGUF/resolve/e630f2b8f6aedf8254c3186438633c1b5eeaf80a/"
    static let model = ModelFile(
        name: "YuE2-3B-Q8_0.gguf",
        size: 3_810_232_064,
        hash: "41121ce97786d7795a325bcf123ca196956c03bb252c9e75384cfc1f2fc19e6b"
    )
    static let vae = ModelFile(
        name: "YuE2-Vae-F32.gguf",
        size: 530_497_344,
        hash: "93e49dfb1970e89ad64cacb17cf13b5d05f6bb30ef7ed3adae3050bcb728638a"
    )
    static let transcriber = ModelFile(
        name: "SheetSage2-Q8_0.gguf",
        size: 105_629_856,
        hash: "95d8fa8761753b4833782a52b68d5c0afa3bd3cfbc03d3dcbbf8ded0c13f611e"
    )
    static let encoder = ModelFile(
        name: "MERT-v2-FullSong-Q8_0.gguf",
        size: 902_283_712,
        hash: "35a6032ec7e8123c02becdefc7bfe10a3adb33faa8a1951dc0af864b4494b8ef"
    )
    static let tokenizer = ModelFile(
        name: "yue2-mothersuperior-realaudio-tokenizer-v4-Q8_0.gguf",
        size: 46_527_328,
        hash: "ab860529c61bcef0350d5e43d4291835b380e76246c48be4f26fa8839fe31ce5"
    )
    static let transcription = [transcriber, encoder]
    static let files = [model, vae]
    static let arguments = ["--model", model.destination.path, "--vae", vae.destination.path]
}

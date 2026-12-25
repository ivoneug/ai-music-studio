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
    static let files = [model, vae]
    static let arguments = ["--model", model.destination.path, "--vae", vae.destination.path]
}

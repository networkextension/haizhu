import Foundation

/// Locates a local MLX model directory at app launch.
///
/// Resolution order:
/// 1. `CLAWAI_MODEL_PATH` environment variable (absolute or `~`-expanded path)
/// 2. `~/Models/ClawAI/<first valid subdirectory>`
/// 3. `~/Documents/huggingface/models/mlx-community/Qwen2.5-1.5B-Instruct-4bit` (default, ~900MB)
/// 4. `~/Documents/huggingface/models/mlx-community/Qwen2.5-7B-Instruct-4bit` (heavier, better quality)
///
/// Returns `nil` if nothing is found, in which case the app falls back to
/// `MockLLMRunner`.
public enum ModelDiscovery {
    public static func locate() -> URL? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser

        if let envPath = ProcessInfo.processInfo.environment["CLAWAI_MODEL_PATH"], !envPath.isEmpty {
            let expanded = (envPath as NSString).expandingTildeInPath
            let url = URL(fileURLWithPath: expanded)
            if isModelDir(url) { return url }
        }

        let modelsRoot = home.appendingPathComponent("Models/ClawAI")
        if let entries = try? fm.contentsOfDirectory(atPath: modelsRoot.path) {
            for entry in entries.sorted() {
                let candidate = modelsRoot.appendingPathComponent(entry)
                if isModelDir(candidate) { return candidate }
            }
        }

        let hfRoot = home.appendingPathComponent("Documents/huggingface/models")
        // Preference: small-but-capable first so first-run users don't need
        // to stage an 8GB model. 7B is listed after as an opt-in upgrade.
        let hfCandidates = [
            "mlx-community/Qwen2.5-1.5B-Instruct-4bit",
            "mlx-community/Qwen2.5-3B-Instruct-4bit",
            "mlx-community/Llama-3.2-3B-Instruct-4bit",
            "mlx-community/Phi-3.5-mini-instruct-4bit",
            "mlx-community/Qwen2.5-7B-Instruct-4bit",
        ]
        for rel in hfCandidates {
            let candidate = hfRoot.appendingPathComponent(rel)
            if isModelDir(candidate) { return candidate }
        }

        return nil
    }

    private static func isModelDir(_ url: URL) -> Bool {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        let configURL = url.appendingPathComponent("config.json")
        guard fm.fileExists(atPath: configURL.path) else { return false }
        if let entries = try? fm.contentsOfDirectory(atPath: url.path) {
            return entries.contains(where: { $0.hasSuffix(".safetensors") || $0.hasSuffix(".npz") })
        }
        return false
    }
}

{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  alsa-lib,
  versionCheckHook,
}:

let
  version = "0.5.0";
  baseUrl = "https://dgpt-assets-prod.nbg1.your-objectstorage.com/releases/cli";

  # Upstream publishes linux-amd64 and a darwin universal binary. There is no
  # linux-arm64 build as of 0.5.0, although install.sh knows the target name.
  sources = {
    x86_64-linux = {
      target = "linux-amd64";
      hash = "sha256-WVMXf/wgwuWIDebPmvM5iLWM39RWMMdPJX1UgRXDFVM=";
    };
    x86_64-darwin = {
      target = "darwin-universal";
      hash = "sha256-laCTJWsrUl4M4dCwXRbnmoYTMEkOMRJDZJcvXT8Hf3s=";
    };
    aarch64-darwin = {
      target = "darwin-universal";
      hash = "sha256-laCTJWsrUl4M4dCwXRbnmoYTMEkOMRJDZJcvXT8Hf3s=";
    };
  };

  platform = stdenvNoCC.hostPlatform.system;
  source = sources.${platform} or (throw "deutschlandgpt-code: unsupported system ${platform}");
in
stdenvNoCC.mkDerivation {
  pname = "deutschlandgpt-code";
  inherit version;

  src = fetchurl {
    url = "${baseUrl}/v${version}/deutschlandgpt-code-${source.target}.tar.gz";
    inherit (source) hash;
  };

  sourceRoot = ".";

  nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [ autoPatchelfHook ];

  # Voice input dlopen()s libasound.so.2 at runtime; autoPatchelfHook adds
  # runtimeDependencies to the RPATH so the lookup succeeds on NixOS.
  runtimeDependencies = lib.optionals stdenvNoCC.hostPlatform.isLinux [ alsa-lib ];

  dontConfigure = true;
  dontBuild = true;
  # Prebuilt and already stripped Go binary.
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 deutschlandgpt-code $out/bin/deutschlandgpt-code
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";

  passthru.updateScript = ./update.sh;

  meta = {
    description = "DeutschlandGPT Code, a coding agent for the terminal";
    homepage = "https://dialog.deutschlandgpt.de/docs/code-cli";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "deutschlandgpt-code";
    platforms = builtins.attrNames sources;
  };
}

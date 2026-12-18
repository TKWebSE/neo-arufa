$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$env:PATH="$env:JAVA_HOME\bin;$env:PATH"
$tools="$env:ANDROID_HOME\build-tools\35.0.1"
$jar="$env:ANDROID_HOME\platforms\android-35\android.jar"
function Invoke-BuildStep($command) {
 & $command @args
 if ($LASTEXITCODE -ne 0) {throw "$command failed"}
}
$out=New-Item -ItemType Directory -Force "build/$([guid]::NewGuid())"
Set-Location $out.FullName
New-Item -ItemType Directory classes | Out-Null
Invoke-BuildStep "$tools\aapt.exe" package -f -M ../../AndroidManifest.xml -S ../../res -A ../../../web -I $jar -F base.apk -J . -m
Invoke-BuildStep javac -encoding UTF-8 -source 8 -target 8 -bootclasspath "$jar;$tools\core-lambda-stubs.jar" -d classes jp/neoalpha/R.java ../../src/jp/neoalpha/Main.java ../../src/jp/neoalpha/Daily.java ../../src/jp/neoalpha/Plan.java
Push-Location classes
Invoke-BuildStep jar cf ../app.jar .
Pop-Location
Invoke-BuildStep "$tools\d8.bat" --lib $jar --min-api 28 app.jar
Invoke-BuildStep "$tools\aapt.exe" add base.apk classes.dex
Invoke-BuildStep "$tools\zipalign.exe" -f 4 base.apk aligned.apk
if (!(Test-Path ../debug.keystore)){
 Invoke-BuildStep keytool -genkeypair -keystore ../debug.keystore -storepass android -keypass android -alias androiddebugkey -keyalg RSA -validity 3650 -dname "CN=Android Debug"
}
Invoke-BuildStep "$tools\apksigner.bat" sign --ks ../debug.keystore --ks-pass pass:android --out ../neo-alpha.apk aligned.apk
Invoke-BuildStep "$tools\apksigner.bat" verify ../neo-alpha.apk

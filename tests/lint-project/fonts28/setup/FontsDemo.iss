[Files]
Source: "..\FontsDemo.exe"; DestDir: "{app}"
; Source: "..\fonts\tahoma.ttf"; DestDir: "{fonts}"
Source: "..\fonts\Free.ttf"; DestDir: "{fonts}"; FontInstall: "Free Sample"
Source: "..\fonts\aptos.ttf"; DestDir: "{fonts}"; FontInstall: "Aptos"
Source: "..\fonts\*"; DestDir: "{app}\fonts"
[UninstallDelete]
Type: files; Name: "{fonts}\segoeui.ttf"

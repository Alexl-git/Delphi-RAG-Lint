unit DLT.V290writepath29.Common;

/// <summary>2.9 WRITEPATH29: the fixture of the area. Two folders, aa and zz, each with a unit DupU of the same shape: the
/// namesake sorts before or after the unit asked for.</summary>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common;

type
  /// <summary>How the unit's bytes are written.</summary>
  TWpEncoding = (weUtf8Bom, weUtf8NoBom, weAnsi, weUtf16);

  /// <summary>One scratch folder with DupU in aa and zz, HelpU and OtherU beside them, and a project in each folder.</summary>
  TWpFx = class
  strict private
    FFx: TC4Fx;
    FEnc: TWpEncoding;
    FBefore: array[0..1] of TBytes;
    function RunIn(const pCwd: string; const pArgs: TArray<string>): TC4Res;
  public
    /// <summary>Writes and indexes the fixture.</summary>
    /// <param name="pTag">Readable tag of the folder.</param>
    /// <param name="pEnc">Encoding of the two units.</param>
    /// <param name="pIndexed">The folders to index: `aa`, `zz` or `aa,zz`; the other one is on the disk only.</param>
    /// <param name="pTwins">True: the two units have the same bytes.</param>
    constructor Create(const pTag: string; pEnc: TWpEncoding; const pIndexed: string; pTwins: Boolean = False);
    /// <summary>Drops the folder.</summary>
    destructor Destroy; override;
    /// <summary>Path of a file of the fixture.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The absolute path.</returns>
    function P(const pName: string): string;
    /// <summary>Path of DupU in one folder.</summary>
    /// <param name="pDir">aa or zz.</param>
    /// <returns>The absolute path.</returns>
    function DupU(const pDir: string): string;
    /// <summary>Runs an engine verb with --db of the fixture and no library.</summary>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <returns>Code and merged output.</returns>
    function Run(const pArgs: TArray<string>): TC4Res;
    /// <summary>As Run, with one of the folders as the current folder.</summary>
    /// <param name="pDir">aa or zz.</param>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <returns>Code and merged output.</returns>
    function RunFrom(const pDir: string; const pArgs: TArray<string>): TC4Res;
    /// <summary>Has DupU of this folder the bytes it was made with?</summary>
    /// <param name="pDir">aa or zz.</param>
    /// <returns>True = untouched.</returns>
    function Untouched(const pDir: string): Boolean;
    /// <summary>The lines of DupU that the run changed or dropped, line end included.</summary>
    /// <param name="pDir">aa or zz.</param>
    /// <returns>Each lost line with its line end written as &lt;CRLF&gt; / &lt;LF&gt;, joined with `|`; the BOM counts as part of the first line.</returns>
    function LostLines(const pDir: string): string;
    /// <summary>Fails when the last line of DupU got a line end.</summary>
    /// <param name="pDir">aa or zz.</param>
    procedure CheckNoLineEndAdded(const pDir: string);
  end;

/// <summary>The bytes of a text in one of the encodings, its BOM included.</summary>
/// <param name="pText">The text.</param>
/// <param name="pEnc">The encoding.</param>
/// <returns>The bytes.</returns>
function WpEncode(const pText: string; pEnc: TWpEncoding): TBytes;

/// <summary>The lines of pOld that pNew does not hold at the matching place, line end included.</summary>
/// <param name="pOld">Text before.</param>
/// <param name="pNew">Text after.</param>
/// <returns>As TWpFx.LostLines; '' when pNew only adds lines.</returns>
function WpLost(const pOld, pNew: string): string;

/// <summary>Bytes as a text that keeps every byte: UTF-16 decoded, everything else one character per byte.</summary>
/// <param name="pBytes">The bytes.</param>
/// <param name="pEnc">The encoding the file was written in.</param>
/// <returns>The text, a BOM included.</returns>
function WpRaw(const pBytes: TBytes; pEnc: TWpEncoding): string;

/// <summary>Writes bytes to a file and creates its folder.</summary>
/// <param name="pPath">The file.</param>
/// <param name="pBytes">The bytes.</param>
procedure WpWrite(const pPath: string; const pBytes: TBytes);

implementation

uses
  System.IOUtils,
  System.Math,
  System.StrUtils,
  DUnitX.TestFramework;

const
  DIRS: array[0..1] of string = ('aa', 'zz');
  LATIN1 = 28591;
  { a buildable project: `$` + (BDS) is set by rsvars }
  DPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>P.dpr</MainSource>' +
    '<DCC_UnitSearchPath>..</DCC_UnitSearchPath></PropertyGroup><ItemGroup><DCCReference Include="..\HelpU.pas"/>' +
    '<DCCReference Include="..\OtherU.pas"/><DCCReference Include="DupU.pas"/></ItemGroup></Project>';

{ ~ is LF, every other line ends with CRLF; no line end after `end.`. #$0416 is outside cp1252. }
function UnitText(const pTag: string; pEnc: TWpEncoding): string;
begin
  var Foreign: string:= if pEnc = weAnsi then #$00FC else #$0416#$4E2D;
  Result:= ('unit DupU;/~interface//uses/  System.SysUtils,/  HelpU,/  System.Classes;//type/  TColorKind = (ckRed, ckBlue);/' +
    '  TFoo = class/  private/    procedure Dead;/  public/    function Sum(pA, pB: Integer): Integer;/  end;//procedure Lone;~' +
    'procedure TakeIt(pList: TStringList);//implementation//{ place ' + pTag + ' ' + Foreign + ' }/procedure TFoo.Dead;/begin/end;/~' +
    'function TFoo.Sum(pA, pB: Integer): Integer;/begin/  Result:= pA + pB;/end;//procedure Lone;/begin/  Help(1);/end;//' +
    'procedure TakeIt(pList: TStringList);/begin/  pList.BeginUpdate;/end;//initialization/  Lone;//end.').Replace('/', #13#10).Replace('~', #10);
end;

function WpEncode(const pText: string; pEnc: TWpEncoding): TBytes;
begin
  case pEnc of
    weUtf8Bom  : Result:= TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(pText);
    weUtf8NoBom: Result:= TEncoding.UTF8.GetBytes(pText);
    weUtf16    : Result:= TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(pText);
  else
    Result:= TEncoding.ANSI.GetBytes(pText);
  end;
end;

function WpRaw(const pBytes: TBytes; pEnc: TWpEncoding): string;
begin
  if pEnc = weUtf16 then Exit(TEncoding.Unicode.GetString(pBytes));
  var Latin: TEncoding:= TEncoding.GetEncoding(LATIN1);
  try
    Result:= Latin.GetString(pBytes);
  finally
    Latin.Free;
  end;
end;

procedure WpWrite(const pPath: string; const pBytes: TBytes);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TFile.WriteAllBytes(pPath, pBytes);
end;

{ the lines with their line ends }
function WholeLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Start: Integer:= 1;
  for var I: Integer:= 1 to Length(pText) do
    if pText[I] = #10 then
    begin
      Result:= Result + [Copy(pText, Start, I - Start + 1)];
      Start:= I + 1;
    end;
  if Start <= Length(pText) then Result:= Result + [Copy(pText, Start, MaxInt)];
end;

function WpLost(const pOld, pNew: string): string;
begin
  Result:= '';
  var Old  : TArray<string>:= WholeLines(pOld);
  var Fresh: TArray<string>:= WholeLines(pNew);
  { Same[I, K] = longest common run of Old from I and Fresh from K }
  var Same: TArray<TArray<Integer>>;
  SetLength(Same, Length(Old) + 1, Length(Fresh) + 1);
  for var I: Integer:= High(Old) downto 0 do
    for var K: Integer:= High(Fresh) downto 0 do
      Same[I, K]:= if Old[I] = Fresh[K] then Same[I + 1, K + 1] + 1 else Max(Same[I + 1, K], Same[I, K + 1]);
  var At: Integer:= 0;
  for var I: Integer:= 0 to High(Old) do
  begin
    while (At <= High(Fresh)) and (Old[I] <> Fresh[At]) and (Same[I, At + 1] = Same[I, At]) do Inc(At);
    if (At <= High(Fresh)) and (Old[I] = Fresh[At]) then Inc(At)
    else Result:= Result + (if Result = '' then '' else '|') + Trim(Old[I]) + (if EndsStr(#13#10, Old[I]) then '<CRLF>' else if EndsStr(#10, Old[I]) then '<LF>' else '');
  end;
end;

constructor TWpFx.Create(const pTag: string; pEnc: TWpEncoding; const pIndexed: string; pTwins: Boolean);
begin
  inherited Create;
  FFx := TC4Fx.Create(pTag);
  FEnc:= pEnc;
  for var I: Integer:= Low(DIRS) to High(DIRS) do
  begin
    FBefore[I]:= WpEncode(UnitText(if pTwins then 'x' else DIRS[I], pEnc), pEnc);
    WpWrite(DupU(DIRS[I]), FBefore[I]);
    FFx.Put('src\' + DIRS[I] + '\P.dpr', 'program P;'#10'uses'#10'  HelpU in ''..\HelpU.pas'','#10'  OtherU in ''..\OtherU.pas'','#10'  DupU in ''DupU.pas'';'#10'begin'#10'end.'#10);
    FFx.Put('src\' + DIRS[I] + '\P.dproj', DPROJ);
  end;
  FFx.Put('src\HelpU.pas', 'unit HelpU;'#10'interface'#10'procedure Help(A: Integer);'#10'implementation'#10'procedure Help(A: Integer);'#10'begin'#10'end;'#10'end.'#10);
  FFx.Put('src\OtherU.pas', 'unit OtherU;'#10'interface'#10'type'#10'  TOther = class end;'#10'implementation'#10'end.'#10);
  { a folder that is not to be indexed is away while the index is made }
  for var Dir: string in DIRS do
    if not ContainsText(pIndexed, Dir) then TDirectory.Move(P('src\' + Dir), P('away'));
  Assert.AreEqual(0, FFx.Run(['index', P('src'), '--db', FFx.Db, '--library-db', 'none']).Code, 'the fixture is indexed');
  for var Dir: string in DIRS do
    if not ContainsText(pIndexed, Dir) then TDirectory.Move(P('away'), P('src\' + Dir));
end;

destructor TWpFx.Destroy;
begin
  FFx.Free;
  inherited;
end;

function TWpFx.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

function TWpFx.DupU(const pDir: string): string;
begin
  Result:= P('src\' + pDir + '\DupU.pas');
end;

function TWpFx.RunIn(const pCwd: string; const pArgs: TArray<string>): TC4Res;
begin
  FFx.Cwd:= pCwd;
  try
    Result:= FFx.Run(pArgs + TArray<string>.Create('--db', FFx.Db));
  finally
    FFx.Cwd:= '';
  end;
end;

function TWpFx.Run(const pArgs: TArray<string>): TC4Res;
begin
  Result:= RunIn('', pArgs);
end;

function TWpFx.RunFrom(const pDir: string; const pArgs: TArray<string>): TC4Res;
begin
  Result:= RunIn(P('src\' + pDir), pArgs);
end;

function TWpFx.Untouched(const pDir: string): Boolean;
begin
  Result:= C4SameBytes(FBefore[IndexText(pDir, DIRS)], TFile.ReadAllBytes(DupU(pDir)));
end;

function TWpFx.LostLines(const pDir: string): string;
begin
  Result:= WpLost(WpRaw(FBefore[IndexText(pDir, DIRS)], FEnc), WpRaw(TFile.ReadAllBytes(DupU(pDir)), FEnc));
end;

procedure TWpFx.CheckNoLineEndAdded(const pDir: string);
begin
  Assert.IsTrue(EndsStr('end.', WpRaw(TFile.ReadAllBytes(DupU(pDir)), FEnc)), 'the file still ends with `end.`');
end;

end.

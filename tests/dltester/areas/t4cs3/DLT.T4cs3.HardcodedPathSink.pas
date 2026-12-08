unit DLT.T4cs3.HardcodedPathSink;

/// <summary>Twin of run_hardcoded_path_sink.ps1: `hardcoded-absolute-path` must flag a path PORTION that reaches a filesystem sink and stay silent otherwise: positive controls (absolute roots reaching a sink), the INFO backstop tier for unreached literals, non-absolute / comment-marker / time-format literals silent, an IP-addressed UNC share and an extended-length path firing while a device namespace stays silent, reaching-definition fallbacks firing, DirectoryExists as a sink, exactly 12 findings in the fixture, and the severity tiers (complete path = warning, unreached literal = info).</summary>
/// <remarks>30 runner checks -> 30 tests, 1:1 (ids = the runner Check names without the runtime line number, which depends on the fixture). Fixture fixtures\hardcoded_path_sink.txt (verbatim from the runner here-string); each case is a table row (statement text -> must fire / silent / warning / info), the statement is located by trimmed equality as the runner does; one spawned hermetic `lint <file>` call (stdout only). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hardcoded_path_sink.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3HardcodedPathSinkTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HardcodedPathSinkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4cs3.Common;

const
  ID_LOCATED = 'fixture lines located';
  ID_EXACT = '8  parameter leaf (form field idiom)';
  EXPECTED_FINDINGS = 12;

type
  /// <summary>A statement of the fixture, found by its trimmed text.</summary>
  TNeedle = record
    Key, Needle: string;
  end;

  /// <summary>One check: id, statement key and mode (F fires, S silent, W warning, I info).</summary>
  TCase = record
    Id, Key, Mode: string;
  end;

const
  NEEDLES: array[0..20] of TNeedle = (
  (Key: 'ln1'; Needle: 'LPath := ''C:\out\report.csv'';'),
  (Key: 'ln2'; Needle: 'AssignFile(F, ''subdir\data.csv'');'),
  (Key: 'ln3'; Needle: 'S := TFileStream.Create(''\\server\share\x.dat'', fmOpenRead);'),
  (Key: 'ln4'; Needle: 'SL.LoadFromFile(''C:\cfg\'' + AName);'),
  (Key: 'ln5'; Needle: 'FolderInUse(''Copy from folder'', ''C:\FROM'');'),
  (Key: 'ln6'; Needle: 'N := Pos(''C:\FROM'', AMess);'),
  (Key: 'ln7'; Needle: 'S := AIni.ReadString(''General'', ''EdtFrom'', ''C:\'');'),
  (Key: 'ln10'; Needle: 'TFile.WriteAllText(''report.csv'', ''x'');'),
  (Key: 'ln11'; Needle: 'LPath := ''C:\dead\store.csv'';'),
  (Key: 'ln12'; Needle: 'if BdsDir = '''' then BdsDir := ''C:\Program Files (x86)\Embarcadero\Studio\37.0'';'),
  (Key: 'ln13'; Needle: 'LPath := ''C:\fallback\out.txt'';'),
  (Key: 'ln14'; Needle: 'if DirectoryExists(''C:\ProgramData\IsThisTheTestBox'') then Exit;'),
  (Key: 'ln15'; Needle: 'S := ''//'';'),
  (Key: 'ln16'; Needle: 'S := ''//\s*(TODO|FIXME|HACK)\b'';'),
  (Key: 'ln17'; Needle: 'S := ''// ---'';'),
  (Key: 'ln18'; Needle: 'S := ''//1'';'),
  (Key: 'ln19'; Needle: 'S := ''\\192.168.1.10\share\data.csv'';'),
  (Key: 'ln20'; Needle: 'S := ''h:nn'';'),
  (Key: 'ln21'; Needle: 'S := ''hh:mm:ss'';'),
  (Key: 'ln22'; Needle: 'S := ''\\.\pipe\Micronite\Greeting'';'),
  (Key: 'ln23'; Needle: 'S := ''\\?\C:\very\long\path\report.csv'';'));
  CASES: array[0..27] of TCase = (
  (Id: '1  local literal -> TFile.WriteAllText'; Key: 'ln1'; Mode: 'F'),
  (Id: '3  UNC path -> TFileStream.Create'; Key: 'ln3'; Mode: 'F'),
  (Id: '4  portion on one side of a concat'; Key: 'ln4'; Mode: 'F'),
  (Id: '5  non-sink domain call now fires'; Key: 'ln5'; Mode: 'F'),
  (Id: '6  search needle now fires'; Key: 'ln6'; Mode: 'F'),
  (Id: '7  IniFile default now fires'; Key: 'ln7'; Mode: 'F'),
  (Id: '10 bare filename, allowed by spec'; Key: 'ln10'; Mode: 'S'),
  (Id: '15 ''//'' comment marker'; Key: 'ln15'; Mode: 'S'),
  (Id: '16 ''//\s*(TODO...)'' regex fragment'; Key: 'ln16'; Mode: 'S'),
  (Id: '17 ''// ---'' doc rule'; Key: 'ln17'; Mode: 'S'),
  (Id: '18 ''//1'' doc-comment prefix'; Key: 'ln18'; Mode: 'S'),
  (Id: '20 ''h:nn'' time format'; Key: 'ln20'; Mode: 'S'),
  (Id: '21 ''hh:mm:ss'' time format'; Key: 'ln21'; Mode: 'S'),
  (Id: '19 IP-addressed UNC share fires'; Key: 'ln19'; Mode: 'F'),
  (Id: '22 ''\\.\pipe\...'' device namespace, SILENT'; Key: 'ln22'; Mode: 'S'),
  (Id: '23 ''\\?\C:\...'' extended length, FIRES'; Key: 'ln23'; Mode: 'F'),
  (Id: '2  relative path -> AssignFile, now SILENT'; Key: 'ln2'; Mode: 'S'),
  (Id: '12 env, then hardcoded fallback'; Key: 'ln12'; Mode: 'F'),
  (Id: '13 hardcoded default, cond. overwrite'; Key: 'ln13'; Mode: 'F'),
  (Id: '14 DirectoryExists is a sink'; Key: 'ln14'; Mode: 'F'),
  (Id: '11 dead store fires at the info tier'; Key: 'ln11'; Mode: 'F'),
  (Id: '1  ''C:\out\report.csv'' is warning'; Key: 'ln1'; Mode: 'W'),
  (Id: '3  UNC share is warning'; Key: 'ln3'; Mode: 'W'),
  (Id: '12 drive-rooted fallback is warning'; Key: 'ln12'; Mode: 'W'),
  (Id: '5  non-sink domain call is info'; Key: 'ln5'; Mode: 'I'),
  (Id: '6  search needle is info'; Key: 'ln6'; Mode: 'I'),
  (Id: '7  IniFile default is info'; Key: 'ln7'; Mode: 'I'),
  (Id: '11 dead store is info, not warning'; Key: 'ln11'; Mode: 'I'));

/// <summary>1-based line of the first fixture line whose trimmed text equals the needle; -1 when absent.</summary>
function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pNeedle then
      Exit(I + 1);
end;

procedure TDLT4cs3HardcodedPathSinkTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3hcsink');
  try
    var Pas: string:= Fx.P('HardcodedPathSink.pas');
    TFile.WriteAllText(Pas, TT4cs3.Fixture('hardcoded_path_sink.txt'), TEncoding.ASCII);
    var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
    var Located: Boolean:= True;
    var LineByKey: array[0..High(NEEDLES)] of Integer;
    for var I: Integer:= 0 to High(NEEDLES) do
    begin
      LineByKey[I]:= LineOf(Lines, NEEDLES[I].Needle);
      Located:= Located and (LineByKey[I] > 0);
    end;
    FRec.Add(ID_LOCATED, Located);
    var Fired: TArray<Integer>:= nil;
    var Sev: array of string;
    SetLength(Sev, Length(Lines) + 2);
    for var M: TMatch in TRegEx.Matches(TT4cs3.Eng(Fx, ['lint', Pas]).StdOut, ':(\d+):\d+\s+\[(\w+)\]\s+hardcoded-absolute-path:') do
    begin
      var Ln: Integer:= StrToInt(M.Groups[1].Value);
      if not TT4cs3.Has(Fired, Ln) then
        Fired:= Fired + [Ln];
      if Ln < Length(Sev) then
        Sev[Ln]:= M.Groups[2].Value;
    end;
    for var C: TCase in CASES do
    begin
      var Ln: Integer:= -1;
      for var I: Integer:= 0 to High(NEEDLES) do
        if NEEDLES[I].Key = C.Key then
          Ln:= LineByKey[I];
      var Got: string:= (if (Ln > 0) and (Ln < Length(Sev)) then Sev[Ln] else '');
      case C.Mode[1] of
        'F': FRec.Add(C.Id, TT4cs3.Has(Fired, Ln), 'line ' + IntToStr(Ln) + ' fired=' + TT4cs3.Show(Fired));
        'S': FRec.Add(C.Id, not TT4cs3.Has(Fired, Ln), 'line ' + IntToStr(Ln) + ' fired=' + TT4cs3.Show(Fired));
        'W': FRec.Add(C.Id, Got = 'warning', 'got ''' + Got + '''');
        'I': FRec.Add(C.Id, Got = 'info', 'got ''' + Got + '''');
      end;
    end;
    FRec.Add(ID_EXACT, Length(Fired) = EXPECTED_FINDINGS, 'expected exactly 12 findings, got ' + IntToStr(Length(Fired)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3HardcodedPathSinkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3HardcodedPathSinkTest.T1HardcodedPathSinkCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HardcodedPathSinkCheck', [
    ID_LOCATED, CASES[0].Id, CASES[1].Id, CASES[2].Id, CASES[3].Id, CASES[4].Id, CASES[5].Id, CASES[6].Id, CASES[7].Id, CASES[8].Id, CASES[9].Id,
    CASES[10].Id, CASES[11].Id, CASES[12].Id, CASES[13].Id, CASES[14].Id, CASES[15].Id, CASES[16].Id, CASES[17].Id, CASES[18].Id, CASES[19].Id,
    CASES[20].Id, CASES[21].Id, CASES[22].Id, CASES[23].Id, CASES[24].Id, CASES[25].Id, CASES[26].Id, CASES[27].Id, ID_EXACT]);
  TDUnitX.RegisterTestFixture(TDLT4cs3HardcodedPathSinkTest);

end.
unit DLT.T4cs4.QueryListKind;

/// <summary>Twin of run_query_list_kind.ps1: `query --kind &lt;k&gt; --all` lists EVERY symbol of a kind (no name, no doc clause, no row cap): 250 units, one of them documented, are all listed in text and JSON; --kind class lists classes, not units; `--kind unit` without --all and `--all` without --kind keep their exit-2 answers.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1. The fixture is 250 one-unit files written by the twin; every engine call is spawned (stdout only for the list checks, as the runner's 2&gt;$null). Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_list_kind.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4QueryListKindTest = class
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
    procedure T1ListKindCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common;

const
  UNIT_COUNT = 250;
  ID_INDEXED = 'fixture indexed';
  ID_EXIT0 = 'exits 0';
  ID_ALL = 'text lists all 250 units (more than sql''s 200-row default)';
  ID_DOC = 'the DOCUMENTED unit LU001 is listed (not the --no-docs filter)';
  ID_JSON = '--json parses and lists all 250 units';
  ID_CLASS = 'query --kind class --all lists TListMe';
  ID_NOUNIT = 'and lists no unit rows';
  ID_NOALL = 'query --kind unit WITHOUT --all still exits 2 asking for --name';
  ID_NOKIND = 'query --all WITHOUT --kind exits 2 and names --kind';

/// <summary>The distinct LUnnn names in a text.</summary>
function UnitNames(const pText: string): TArray<string>;
begin
  var S: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pText, '\bLU\d{3}\b') do
      S.AddOrSetValue(M.Value, True);
    Result:= S.Keys.ToArray;
  finally
    S.Free;
  end;
end;

procedure TDLT4cs4QueryListKindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4listkind');
  try
    for var K: Integer:= 1 to UNIT_COUNT do
    begin
      var Name: string:= Format('LU%.3d', [K]);
      var Doc: string:= (if K = 1 then '/// <summary>The one DOCUMENTED unit -- a --no-docs filter would drop it.</summary>'#13#10 else '');
      var Cls: string:= (if K = 2 then 'type'#13#10'  TListMe = class'#13#10'  end;'#13#10 else '');
      TFile.WriteAllText(Fx.P(Name + '.pas'), Doc + 'unit ' + Name + ';'#13#10#13#10'interface'#13#10#13#10 + Cls + 'implementation'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
    end;
    var Db: string:= Fx.P('list.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add(ID_INDEXED, TFile.Exists(Db) and (Ix.ExitCode = 0), 'exit=' + IntToStr(Ix.ExitCode));
    var T: TDLProcResult:= TT3.Go(Fx, ['query', '--kind', 'unit', '--all', '--db', Db]);
    var Found: TArray<string>:= UnitNames(T.StdOut);
    FRec.Add(ID_EXIT0, T.ExitCode = 0, 'exit=' + IntToStr(T.ExitCode));
    FRec.Add(ID_ALL, Length(Found) = UNIT_COUNT, 'found=' + IntToStr(Length(Found)));
    FRec.Add(ID_DOC, T.StdOut.Contains('LU001'), '');
    var J: TDLProcResult:= TT3.Go(Fx, ['query', '--kind', 'unit', '--all', '--json', '--db', Db]);
    var JNames: Integer:= 0;
    var V: TJSONValue:= TJSONObject.ParseJSONValue(J.StdOut.Trim);
    try
      if V is TJSONArray then
      begin
        var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
        try
          for var E: TJSONValue in TJSONArray(V) do
          begin
            var N: string:= C4Str(E, 'name');
            if TRegEx.IsMatch(N, '^LU\d{3}$') then
              Seen.AddOrSetValue(N, True);
          end;
          JNames:= Seen.Count;
        finally
          Seen.Free;
        end;
      end;
    finally
      V.Free;
    end;
    FRec.Add(ID_JSON, JNames = UNIT_COUNT, 'unit names=' + IntToStr(JNames));
    var C: TDLProcResult:= TT3.Go(Fx, ['query', '--kind', 'class', '--all', '--db', Db]);
    FRec.Add(ID_CLASS, C4Rx(C.StdOut, '\bTListMe\b'), 'out=' + C.StdOut);
    FRec.Add(ID_NOUNIT, not C4Rx(C.StdOut, '\bunit\b.*\bLU\d{3}\b'), C.StdOut);
    var O1: TDLProcResult:= TT3.Go(Fx, ['query', '--kind', 'unit', '--db', Db]);
    FRec.Add(ID_NOALL, (O1.ExitCode = 2) and C4Rx(O1.Both, '--name'), 'exit=' + IntToStr(O1.ExitCode));
    var O2: TDLProcResult:= TT3.Go(Fx, ['query', '--all', '--db', Db]);
    FRec.Add(ID_NOKIND, (O2.ExitCode = 2) and C4Rx(O2.Both, '--kind'), 'exit=' + IntToStr(O2.ExitCode) + ' out=' + O2.Both.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4QueryListKindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4QueryListKindTest.T1ListKindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ListKindCheck', [ID_INDEXED, ID_EXIT0, ID_ALL, ID_DOC, ID_JSON, ID_CLASS, ID_NOUNIT, ID_NOALL, ID_NOKIND]);
  TDUnitX.RegisterTestFixture(TDLT4cs4QueryListKindTest);

end.

unit DLT.V1683Pipe.LhTypes;

/// <summary>Twin of run_lh_types.ps1 (1.45 lane lh): exception-escapes-thread, network-client-without-timeout and
/// wait-while-holding-lock use the static type and ancestry the index holds. Per rule: the full index fires exactly on
/// the TRIGGER-LH-* marker lines; a copy with ref_types dropped and `lint` with no index answer as today.</summary>
/// <remarks>Same 13 checks as the runner (13 checks -> 13 tests: the dropped-table control and four per rule). The
/// engine is SPAWNED; the control DB is a scratch copy whose ref_types table is dropped through FireDAC (the sql verb
/// is read-only). Every run names its scratch DB with an explicit --db, except the runner's own `lint` with no
/// index. Category v1683pipe.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lh_types.ps1 twin.</summary>
  [TestFixture]
  [Category('v1683pipe')]
  TDLV1683PipeLhTypes = class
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
    procedure LhTypesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.V1683Pipe.Common;

type
  TCase = record
    Rule, Tag: string;
    Today: TArray<string>;
  end;

function MakeCase(const pRule, pTag: string; const pToday: TArray<string>): TCase;
begin
  Result.Rule:= pRule;
  Result.Tag:= pTag;
  Result.Today:= pToday;
end;

{ 1-based lines of the file holding "// <prefix>" for any prefix, sorted (the runner's Markers). }
function Markers(const pFile: string; const pPrefixes: array of string): string;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  var Found: TList<Integer>:= TList<Integer>.Create;
  try
    for var P: string in pPrefixes do
      for var I: Integer:= 0 to High(Lines) do
        if Lines[I].Contains('// ' + P) then
          Found.Add(I + 1);
    Found.Sort;
    Result:= '';
    for var N: Integer in Found do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  finally
    Found.Free;
  end;
end;

{ The runner's ToLines: sorted start_lines of the rule's findings in uLhUse (stdout parsed from the first '['). }
function ToLines(const pStdOut, pRule: string): string;
begin
  Result:= '';
  var B: Integer:= pStdOut.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut.Substring(B));
  if not (J is TJSONArray) then
  begin
    J.Free;
    Exit;
  end;
  var Found: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TJSONValue in TJSONArray(J) do
      if SameText(F.GetValue<string>('rule', ''), pRule) and TPipe.M(F.GetValue<string>('file_path', ''), 'uLhUse') then
        Found.Add(F.GetValue<Integer>('start_line', 0));
    Found.Sort;
    for var N: Integer in Found do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  finally
    Found.Free;
    J.Free;
  end;
end;

procedure DropRefTypes(const pDb: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('DROP TABLE ref_types');
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLV1683PipeLhTypes.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v1683lhtypes');
  try
    Fx.CopyFixture('tests\lint-project\lh-types', 'src');
    var Src: string:= Fx.P('src');
    var Use: string:= Fx.P('src\uLhUse.pas');
    var Db: string:= Fx.P('lh.sqlite');
    var Old: string:= Fx.P('old.sqlite');
    TPipe.Go(Fx.Work, ['index', Src, '--db', Db], []);
    TFile.Copy(Db, Old);
    DropRefTypes(Old);
    var Gone: string:= TPipe.Go(Fx.Work, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types'''], []).Both;
    FRec.Add('the control DB really has no ref_types', TPipe.M(Gone, '\b0 row'), Gone);

    var Cases: TArray<TCase>:= [
      MakeCase('exception-escapes-thread', 'THREAD', ['CONTROL-LH-THREAD']),
      MakeCase('network-client-without-timeout', 'NET', []),
      MakeCase('wait-while-holding-lock', 'LOCK', ['TRIGGER-LH-LOCK', 'CONTROL-LH-LOCK'])];
    for var C: TCase in Cases do
    begin
      var Want: string:= Markers(Use, ['TRIGGER-LH-' + C.Tag]);
      FRec.Add(C.Rule + ' has a trigger and a control in the fixture', (Want <> '') and (Markers(Use, ['CONTROL-LH-' + C.Tag]) <> ''));
      var Full: string:= ToLines(TPipe.Go(Fx.Work, ['lint-all', '--db', Db, '--format', 'json', '--rule', C.Rule], []).Out, C.Rule);
      FRec.Add(C.Rule + ' with the index fires exactly on the TRIGGER lines', Full = Want, 'got [' + Full + '] want [' + Want + ']');
      var WantToday: string:= Markers(Use, C.Today);
      var NoTbl: string:= ToLines(TPipe.Go(Fx.Work, ['lint-all', '--db', Old, '--format', 'json', '--rule', C.Rule], []).Out, C.Rule);
      FRec.Add(C.Rule + ' with ref_types dropped answers as today', NoTbl = WantToday, 'got [' + NoTbl + '] want [' + WantToday + ']');
      var NoIdx: string:= ToLines(TPipe.Go(Fx.Work, ['lint', Use, '--format', 'json', '--rule', C.Rule], []).Out, C.Rule);
      FRec.Add(C.Rule + ' with no index answers as today', NoIdx = WantToday, 'got [' + NoIdx + '] want [' + WantToday + ']');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV1683PipeLhTypes.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV1683PipeLhTypes.LhTypesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('LhTypesCheck', ['the control DB really has no ref_types',
    'exception-escapes-thread has a trigger and a control in the fixture', 'exception-escapes-thread with the index fires exactly on the TRIGGER lines',
    'exception-escapes-thread with ref_types dropped answers as today', 'exception-escapes-thread with no index answers as today',
    'network-client-without-timeout has a trigger and a control in the fixture', 'network-client-without-timeout with the index fires exactly on the TRIGGER lines',
    'network-client-without-timeout with ref_types dropped answers as today', 'network-client-without-timeout with no index answers as today',
    'wait-while-holding-lock has a trigger and a control in the fixture', 'wait-while-holding-lock with the index fires exactly on the TRIGGER lines',
    'wait-while-holding-lock with ref_types dropped answers as today', 'wait-while-holding-lock with no index answers as today']);
  TDUnitX.RegisterTestFixture(TDLV1683PipeLhTypes);

end.
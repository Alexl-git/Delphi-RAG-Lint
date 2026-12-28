unit DLT.V300orm.LineEnds;

/// <summary>2.10: the generators on units with LF and with mixed line ends: the same input changes no byte, another input gives the
/// same text as in a unit with CRLF, and every line that stays keeps its own end.</summary>
/// <remarks>Category v300orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.T2c4.Common, DLT.V260ormbind26.Common;

type
  /// <summary>update-orm and gen-param-array on units with other line ends than their own.</summary>
  [TestFixture]
  [Category('v300orm')]
  TDLV300OrmLineEnds = class
  strict private
    FRig: TBindRig;
    procedure Same(const pDir: string);
    function Newer(const pDir: string): TDLProcResult;
  public
    /// <summary>One repository, a second one whose table has more columns, and units that update-orm brought to it with CRLF.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>update-orm with the same repository, then with more columns, then again.</summary>
    [Test] [TestCase('LF', '0')] [TestCase('mixed', '1')] [TestCase('mixed, first line LF', '2')]
    procedure UpdateKeepsLineEnds(pKind: Integer);
    /// <summary>gen-param-array: the block, the same input again, another step size, the same again.</summary>
    [Test] [TestCase('LF', '0')] [TestCase('mixed', '1')] [TestCase('mixed, first line LF', '2')]
    procedure ParamArrayKeepsLineEnds(pKind: Integer);
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Generics.Collections, DLT.T3s1.Common, DLT.T4e.Dcc;

const
  AREA = 'v300orm';
  NEWER_REPO = 'r2.dlrepo';
  APPLY = '--apply';
  CRLF_DIR = 'crlf';
  KIND_LF = 0;
  KIND_MIXED_LF_FIRST = 2;
  UNITS = 8;
  MSG_LEN = 1500;
  PA_UNIT = 'p\uFolders.pas';

type
  TUnits = TDictionary<string, string>;

{ the text with LF only, or with LF on every third line }
function WithEnds(const pText: string; pKind: Integer): string;
const
  EACH = 3;
begin
  var Lines: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  if pKind = KIND_LF then
    Exit(string.Join(#10, Lines));
  var Parts: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 0 to High(Lines) do
    begin
      Parts.Append(Lines[I]);
      if I < High(Lines) then
        Parts.Append(if (I + pKind) mod EACH = EACH - 1 then #10 else #13#10);
    end;
    Result:= Parts.ToString;
  finally
    Parts.Free;
  end;
  if pKind = KIND_MIXED_LF_FIRST then
    Assert.IsTrue(Result.IndexOf(#13) > Result.IndexOf(#10), 'control: the first line ends with LF');
end;

{ each line that occurs once in the old and once in the new text ends as before }
procedure EndsKept(const pOld, pNew, pName: string);
const
  MIN_LINES = 3;
  { the line -> its end; twice in the text = '' }
  function Ends(const pText: string): TUnits;
  begin
    Result:= TUnits.Create;
    for var Line: string in pText.Split([#10]) do
    begin
      var Key: string:= Line.TrimRight([#13]);
      if Result.ContainsKey(Key) then
        Result[Key]:= ''
      else
        Result.Add(Key, if Line.EndsWith(#13) then 'CRLF' else 'LF');
    end;
  end;
begin
  var Old: TUnits:= Ends(pOld);
  var New: TUnits:= Ends(pNew);
  try
    var Compared: Integer:= 0;
    for var Pair: TPair<string, string> in Old do
    begin
      var Now: string:= '';
      if (Pair.Value = '') or not New.TryGetValue(Pair.Key, Now) or (Now = '') then
        Continue;
      Inc(Compared);
      Assert.AreEqual(Pair.Value, Now, pName + ': [' + Pair.Key + ']');
    end;
    Assert.IsTrue(Compared >= MIN_LINES, pName + ': control: lines were compared');
  finally
    New.Free;
    Old.Free;
  end;
end;

procedure TDLV300OrmLineEnds.SetupFixture;
begin
  FRig:= TBindRig.Create('v300ormends', AREA, 'one.sql');
  for var Args: TArray<string> in [TArray<string>.Create('init'), TArray<string>.Create('seed-fb', '--ddl', FRig.P('two.sql'), APPLY)] do
  begin
    var R: TDLProcResult:= FRig.VerbOn(FRig.P(NEWER_REPO), Args[0], Copy(Args, 1));
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  end;
  FRig.Generate('old', []);
  TDirectory.Copy(FRig.P('old'), FRig.P(CRLF_DIR));
  Newer(CRLF_DIR);
end;

procedure TDLV300OrmLineEnds.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

function TDLV300OrmLineEnds.Newer(const pDir: string): TDLProcResult;
begin
  Result:= FRig.VerbOn(FRig.P(NEWER_REPO), 'update-orm', ['--code-dir', FRig.P(pDir + '\orm'), '--server-dir', FRig.P(pDir + '\srv'),
    '--client-dir', FRig.P(pDir + '\cli'), '--no-backup', '--no-manifest', APPLY]);
  Assert.AreEqual(0, Result.ExitCode, pDir + ': ' + Copy(Result.Both, 1, MSG_LEN));
end;

{ the text of every unit in the folder equals the one update-orm made with CRLF }
procedure TDLV300OrmLineEnds.Same(const pDir: string);
begin
  for var FileName: string in TDirectory.GetFiles(FRig.P(CRLF_DIR), '?BIN27*.PAS', TSearchOption.soAllDirectories) do
    Assert.AreEqual(TFile.ReadAllText(FileName).Replace(#13#10, #10),
      TFile.ReadAllText(FileName.Replace('\' + CRLF_DIR + '\', '\' + pDir + '\')).Replace(#13#10, #10), False, FileName);
end;

procedure TDLV300OrmLineEnds.UpdateKeepsLineEnds(pKind: Integer);
begin
  var Dir: string:= 'k' + IntToStr(pKind);
  TDirectory.Copy(FRig.P('old'), FRig.P(Dir));
  var Before: TUnits:= TUnits.Create;
  try
    for var FileName: string in TDirectory.GetFiles(FRig.P(Dir), '?BIN27*.PAS', TSearchOption.soAllDirectories) do
    begin
      TFile.WriteAllText(FileName, WithEnds(TFile.ReadAllText(FileName), pKind), TEncoding.ASCII);
      Before.Add(FileName, TFile.ReadAllText(FileName));
    end;
    Assert.AreEqual(UNITS, Integer(Before.Count), 'control: interface, class, server and client unit of two tables');
    var R: TDLProcResult:= FRig.Update(Dir, ['--client-dir', FRig.P(Dir + '\cli')]);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    for var FileName: string in Before.Keys do
      Assert.AreEqual(Before[FileName], TFile.ReadAllText(FileName), False, 'the same repository: ' + FileName);
    Newer(Dir);
    Same(Dir);
    for var FileName: string in Before.Keys do
    begin
      var Text: string:= TFile.ReadAllText(FileName);
      EndsKept(Before[FileName], Text, FileName);
      if pKind = KIND_LF then
        Assert.IsFalse(Text.Contains(#13), 'a CR in a unit with LF: ' + FileName);
    end;
    for var FileName: string in Before.Keys.ToArray do
      Before[FileName]:= TFile.ReadAllText(FileName);
    Newer(Dir);
    for var FileName: string in Before.Keys do
      Assert.AreEqual(Before[FileName], TFile.ReadAllText(FileName), False, 'the second run: ' + FileName);
  finally
    Before.Free;
  end;
end;

procedure TDLV300OrmLineEnds.ParamArrayKeepsLineEnds(pKind: Integer);
const
  STEP: array [0 .. 1] of string = ('20000', '500');
begin
  var Fx: TC4Fx:= TC4Fx.Create('v300paends');
  try
    Fx.CopyFixture('tests\fieldrepo\paramarray\proj', 'p');
    var Start: string:= WithEnds('unit uFolders;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  One = 1;'#13#10'  Two = 2;'#13#10#13#10 +
      'implementation'#13#10#13#10'end.'#13#10, pKind);
    TFile.WriteAllText(Fx.P(PA_UNIT), Start, TEncoding.ASCII);
    for var Size: string in STEP do
    begin
      var Args: TArray<string>:= ['repo', 'gen-param-array', '--in', Fx.P(PA_UNIT), '--project', Fx.P('p\PaDemo.dproj'), APPLY,
        '--platform', 'win64', '--step-size', Size];
      var R: TDLProcResult:= TT4eDcc.GatedRun(TT3.Exe, Args, Fx.Work);
      Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
      var Text: string:= TFile.ReadAllText(Fx.P(PA_UNIT));
      Assert.IsTrue(Text.Contains('STEPSIZE = ' + Size + ';'), 'control: the block of ' + Size);
      Assert.AreEqual(Text.IndexOf('STEPSIZE = '), Text.LastIndexOf('STEPSIZE = '), 'one block');
      EndsKept(Start, Text, PA_UNIT);
      if pKind = KIND_LF then
        Assert.IsFalse(Text.Contains(#13), 'a CR in a unit with LF');
      R:= TT4eDcc.GatedRun(TT3.Exe, Args, Fx.Work);
      Assert.IsTrue(R.StdOut.Contains('uFolders: up-to-date'), Copy(R.Both, 1, MSG_LEN));
      Assert.AreEqual(Text, TFile.ReadAllText(Fx.P(PA_UNIT)), False, 'the second run');
    end;
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300OrmLineEnds);

end.
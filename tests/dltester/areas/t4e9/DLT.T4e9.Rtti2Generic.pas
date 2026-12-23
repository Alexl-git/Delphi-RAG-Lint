unit DLT.T4e9.Rtti2Generic;

/// <summary>Twin of run_v151_RTTI2_generic.ps1: rtti-unavailable on GENERIC types (wave v151 lane RTTI2): the "// EXPECT <sub-kind> <severity>" lines of tests\autotest\fixtures\v151-RTTI2\generic\uRttiGeneric.pas carry exactly one finding each (RUN 1, positive control: an engine without the generic checks reports none), the rule ships ON since 1.67 and a plain lint-all reports the same lines (RUN 2), `lint <file> --rule` agrees (RUN 3), and with the stand-in library index the "// LIBONLY" lines fire too (RUN 4).</summary>
/// <remarks>No compile at test time (the fixture constructs were compiled once, by hand). The runner's Get-HermeticEngine copy is replaced by the process route on TDLPaths.EngineExe (the tree-build engine has no manifest); every call passes --db / --library-db on a scratch copy. 9 checks -> 9 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_RTTI2_generic.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9Rtti2GenericTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9Rtti2GenericCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.DateUtils,
  DLT.Paths,
  DLT.T4e9.Common;

const
  FIXTURE = 'tests\autotest\fixtures\v151-RTTI2\generic';
  RULE = 'rtti-unavailable';
  UNIT_NAME = 'uRttiGeneric.pas';
  MIN_EXPECT = 8; { v240 ORMGEN24: the DefineProperties line of Owned no longer fires }
  LIB_EXPECT = 2;
  C_PIDX = 'project index exits 0';
  C_LIDX = 'library index exits 0';
  C_CTL = 'CONTROL the fixture names expectations';
  C_R1 = 'RUN 1 exactly the EXPECT lines fire, with sub-kind and severity';
  C_R1M = 'RUN 1 the generic-method message names the lost method-table entry';
  C_R1D = 'RUN 1 the DefineProperties case is silent (v240)';
  C_R2 = 'RUN 2 plain lint-all: the rule ships ON (1.67 DEFAULTS167) and reports the RUN 1 lines';
  C_R3 = 'RUN 3 lint <file> --rule: the same findings';
  C_R4 = 'RUN 4 with the library: the LIBONLY lines fire too';

type
  /// <summary>The findings of one run, reduced to what the runner compares.</summary>
  TRtFindings = record
    Keys: string;
    Count: Integer;
    ApplyHit, OwnedHit: Integer;
  end;

function Ids: TArray<string>;
begin
  Result:= [C_PIDX, C_LIDX, C_CTL, C_R1, C_R1M, C_R1D, C_R2, C_R3, C_R4];
end;

// the runner's Expected(): "// TAG sub-kind severity" lines as "line sub-kind severity", sorted
function Expected(const pFile, pTag: string): TArray<string>;
begin
  Result:= [];
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '//\s*' + pTag + '\s+(\S+)\s+(\S+)');
    if M.Success then
      Result:= Result + [Format('%d %s %s', [I + 1, M.Groups[1].Value, M.Groups[2].Value])];
  end;
end;

function SortedJoin(const pKeys: TArray<string>): string;
begin
  var L: TArray<string>:= Copy(pKeys);
  TArray.Sort<string>(L);
  Result:= string.Join(' | ', L);
end;

// the runner's Parse-Findings + KeysOf over the findings of RULE (optionally only those of pFile)
function Scan(const pText, pFile: string): TRtFindings;
begin
  Result.Keys:= '';
  Result.Count:= 0;
  Result.ApplyHit:= 0;
  Result.OwnedHit:= 0;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  if J is not TJSONArray then
  begin
    J.Free;
    Exit;
  end;
  try
    var Keys: TArray<string>:= [];
    for var E: TJSONValue in TJSONArray(J) do
    begin
      if (C4Str(E, 'rule') <> RULE) or ((pFile <> '') and not C4Str(E, 'file_path').EndsWith(pFile, True)) then
        Continue;
      var Msg: string:= C4Str(E, 'message');
      var Sev: string:= C4Str(E, 'severity');
      Keys:= Keys + [Format('%d %s %s', [C4Int(E, 'start_line'), Msg.Split([':'])[0], Sev])];
      if C4Rx(Msg, 'Apply') and C4Rx(Msg, 'MethodAddress') then
        Inc(Result.ApplyHit);
      { v240 ORMGEN24: any finding on Owned (DefineProperties streams it, so none is expected) }
      if C4Rx(Msg, '\bOwned\b') then
        Inc(Result.OwnedHit);
    end;
    Result.Count:= Length(Keys);
    Result.Keys:= SortedJoin(Keys);
  finally
    J.Free;
  end;
end;

procedure TDLT4e9Rtti2GenericTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9rtti2');
  try
    try
      var Src: string:= Fx.P('src');
      var Lib: string:= Fx.P('lib');
      TDirectory.CreateDirectory(Src);
      TDirectory.CreateDirectory(Lib);
      var Fix: string:= TDLPaths.Repo(FIXTURE);
      for var F: string in TDirectory.GetFiles(Fix, '*.pas') do
        TFile.Copy(F, TPath.Combine(Src, TPath.GetFileName(F)), True);
      for var F: string in TDirectory.GetFiles(TPath.Combine(Fix, 'lib'), '*.pas') do
        TFile.Copy(F, TPath.Combine(Lib, TPath.GetFileName(F)), True);
      var Db: string:= Fx.P('rtti2.sqlite');
      var LibDb: string:= Fx.P('library-rtti2.sqlite');
      Fx.OutOnly:= True;
      var R: TC4Res:= Fx.Run(['index', Src, '--db', Db]);
      FRec.Add(C_PIDX, R.Code = 0, 'exit ' + R.Code.ToString);
      R:= Fx.Run(['index', Lib, '--db', LibDb]);
      FRec.Add(C_LIDX, R.Code = 0, 'exit ' + R.Code.ToString);
      var UnitPath: string:= TPath.Combine(Src, UNIT_NAME);
      var Want: string:= SortedJoin(Expected(UnitPath, 'EXPECT'));
      var LibWant: TArray<string>:= Expected(UnitPath, 'LIBONLY');
      FRec.Add(C_CTL, (Length(Expected(UnitPath, 'EXPECT')) >= MIN_EXPECT) and (Length(LibWant) = LIB_EXPECT),
        Format('%d EXPECT, %d LIBONLY', [Length(Expected(UnitPath, 'EXPECT')), Length(LibWant)]));

      R:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--rule', RULE, '--format', 'json']);
      var F1: TRtFindings:= Scan(R.Out, '');
      FRec.Add(C_R1, F1.Keys = Want, 'got [' + F1.Keys + '] want [' + Want + ']');
      FRec.Add(C_R1M, F1.ApplyHit = 1, 'hits ' + F1.ApplyHit.ToString);
      FRec.Add(C_R1D, F1.OwnedHit = 0, 'hits ' + F1.OwnedHit.ToString);

      R:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--format', 'json']);
      var F2: TRtFindings:= Scan(R.Out, '');
      FRec.Add(C_R2, F2.Keys = Want, 'got [' + F2.Keys + '] want [' + Want + ']');

      R:= Fx.Run(['lint', UnitPath, '--db', Db, '--library-db', 'none', '--rule', RULE, '--json']);
      var F3: TRtFindings:= Scan(R.Out, '');
      FRec.Add(C_R3, F3.Keys = Want, 'got [' + F3.Keys + ']');

      R:= Fx.Run(['lint-all', '--db', Db, '--db', LibDb, '--rule', RULE, '--format', 'json']);
      var F4: TRtFindings:= Scan(R.Out, UNIT_NAME);
      var All: TArray<string>:= Expected(UnitPath, 'EXPECT') + LibWant;
      FRec.Add(C_R4, F4.Keys = SortedJoin(All), 'got [' + F4.Keys + ']');
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9Rtti2GenericTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9Rtti2GenericTest.TT4e9Rtti2GenericCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9Rtti2GenericCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9Rtti2GenericTest);

end.
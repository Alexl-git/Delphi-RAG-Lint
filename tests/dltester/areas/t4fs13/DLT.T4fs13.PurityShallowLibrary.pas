unit DLT.T4fs13.PurityShallowLibrary;

/// <summary>Twin of run_purity_shallow_library.ps1: a routine in a SHALLOW-parsed file (--shallow: call refs only, no read / write / member-access refs) must NOT be stored effect-free. The fixture tests\autotest\fixtures\purity-shallow is indexed twice into scratch DBs, DEEP (positive control: the writers carry their real summaries, the readers stay proven) and SHALLOW (every routine with a body is effect_free = 0, summary '?', witness 'no usage facts (shallow parse)').</summary>
/// <remarks>Twin of run_purity_shallow_library.ps1. 10 checks as the runner (1:1, the shallow per-routine loop expanded to 3 ids). Engine calls are spawned processes on scratch DBs; no real DB is opened. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_shallow_library.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13PurityShallowLibraryTest = class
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
    procedure T1PurityShallowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs13.Common;

type
  TVerdict = record
    Ef: Integer;
    Es: string;
    Ew: string;
  end;

const
  NoRow = -2;
  ShallowRoutines: array[0..2] of string = ('uShallow.SetFlag', 'uShallow.Twice', 'uShallow.TGate.IsOpen');

function IndexMode(pFx: TC4Fx; const pFixtures, pMode: string): string;
begin
  var Src: string:= pFx.P('src_' + pMode);
  TDirectory.CreateDirectory(Src);
  for var F: string in TDirectory.GetFiles(pFixtures, '*.pas') do
    TFile.Copy(F, TPath.Combine(Src, ExtractFileName(F)), True);
  Result:= TT4fDb.Guard(pFx.P(pMode + '.sqlite'));
  TT3.Go(pFx, ['index', Src, '--db', Result, '--' + pMode]);
end;

function Verdict(pFx: TC4Fx; const pDb, pQName: string): TVerdict;
begin
  var Q: string:= 'SELECT ifnull(f.effect_free,-1), ''['' || ifnull(f.effect_summary,'''') || '']'', ''['' || ifnull(f.effect_witness,'''') || '']'' ' +
    'FROM symbols s JOIN symbol_facts f ON f.symbol_id=s.id WHERE s.qualified_name=''' + pQName + '''';
  var R: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--format', 'text', '--query', Q]).Both.Replace(#13, '');
  var M: TMatch:= TRegEx.Match(R, '^\s*(-?\d+)\s+\[(.*?)\]\s+\[(.*)\]\s*$', [roMultiLine]);
  if not M.Success then
  begin
    Result.Ef:= NoRow;
    Result.Es:= '<norow>';
    Result.Ew:= '<norow>';
    Exit;
  end;
  Result.Ef:= StrToInt(M.Groups[1].Value);
  Result.Es:= M.Groups[2].Value;
  Result.Ew:= M.Groups[3].Value;
end;

function UsageRefs(pFx: TC4Fx; const pDb: string): Integer;
begin
  var R: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--format', 'text', '--query',
    'SELECT ''n='' || COUNT(*) FROM refs WHERE kind IN (''read'',''write'',''member-access'')']).Both;
  var M: TMatch:= TRegEx.Match(R, 'n=(\d+)');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

function Detail(const pV: TVerdict): string;
begin
  Result:= IntToStr(pV.Ef) + ' ' + pV.Es + ' | ' + pV.Ew;
end;

procedure TDLT4fs13PurityShallowLibraryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-purity');
  try
    var Fixtures: string:= TDLPaths.Repo('tests\autotest\fixtures\purity-shallow');
    var DeepDb: string:= IndexMode(Fx, Fixtures, 'deep');
    var ShallowDb: string:= IndexMode(Fx, Fixtures, 'shallow');
    FRec.Add('0. both modes indexed', TFile.Exists(DeepDb) and TFile.Exists(ShallowDb));
    var Nd: Integer:= UsageRefs(Fx, DeepDb);
    var Ns: Integer:= UsageRefs(Fx, ShallowDb);
    FRec.Add('0. the deep index holds usage refs, the shallow one none (the modes differ as assumed)', (Nd > 0) and (Ns = 0), 'deep=' + IntToStr(Nd) + ' shallow=' + IntToStr(Ns));

    var V: TVerdict:= Verdict(Fx, DeepDb, 'uShallow.TGate.Open');
    FRec.Add('D1. TGate.Open writes its own field: not proven, summary s', (V.Ef = 0) and TT4s13.RxI(V.Es, 's'), Detail(V));
    V:= Verdict(Fx, DeepDb, 'uShallow.SetFlag');
    FRec.Add('D2. SetFlag writes a global: not proven, summary g', (V.Ef = 0) and TT4s13.RxI(V.Es, 'g'), Detail(V));
    V:= Verdict(Fx, DeepDb, 'uShallow.Twice');
    FRec.Add('D3. Twice is proven in a deep file (the shallow rule does not fire)', V.Ef = 1, Detail(V));
    V:= Verdict(Fx, DeepDb, 'uShallow.TGate.IsOpen');
    FRec.Add('D4. TGate.IsOpen (reads only) is proven in a deep file', V.Ef = 1, Detail(V));

    V:= Verdict(Fx, ShallowDb, 'uShallow.TGate.Open');
    FRec.Add('S0. TGate.Open (field write seen from the facts) keeps s and its witness, and gains ?',
      (V.Ef = 0) and TT4s13.RxI(V.Es, 's') and TT4s13.RxI(V.Es, '\?') and SameText(V.Ew, 'writes field FActive'), Detail(V));
    for var Q: string in ShallowRoutines do
    begin
      V:= Verdict(Fx, ShallowDb, Q);
      FRec.Add('S. ' + Q + ' in a shallow file is ? with the shallow witness',
        (V.Ef = 0) and SameText(V.Es, '?') and SameText(V.Ew, 'no usage facts (shallow parse)'), Detail(V));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13PurityShallowLibraryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13PurityShallowLibraryTest.T1PurityShallowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PurityShallowCheck', ['0. both modes indexed', '0. the deep index holds usage refs, the shallow one none (the modes differ as assumed)',
    'D1. TGate.Open writes its own field: not proven, summary s', 'D2. SetFlag writes a global: not proven, summary g',
    'D3. Twice is proven in a deep file (the shallow rule does not fire)', 'D4. TGate.IsOpen (reads only) is proven in a deep file',
    'S0. TGate.Open (field write seen from the facts) keeps s and its witness, and gains ?',
    'S. uShallow.SetFlag in a shallow file is ? with the shallow witness', 'S. uShallow.Twice in a shallow file is ? with the shallow witness',
    'S. uShallow.TGate.IsOpen in a shallow file is ? with the shallow witness']);
  TDUnitX.RegisterTestFixture(TDLT4fs13PurityShallowLibraryTest);

end.

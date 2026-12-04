unit DLT.T2o1.FpOrm3bAnsi;

/// <summary>Twin of run_v161_fp_orm3b_ansi.ps1: the OOA2 lane (abstract-method-not-overridden, handler-type-never-raised) reads a non-UTF-8 (cp1252) source instead of skipping it.</summary>
/// <remarks>Same two checks as the runner. The fixture is the runner's here-string, kept verbatim as tests\dltester\areas\t2o1\fixtures\fporm3bansi_1.txt; its DEGREE_SIGN marker becomes the single byte $B0 (invalid as UTF-8). The engine runs in-process (TDLEngine), stdout and stderr apart as the runner's 2&gt;file. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_fp_orm3b_ansi.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1FpOrm3bAnsiTest = class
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
    procedure O1FpOrm3bAnsiCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.TwinKit;

const
  AnsiByte = $B0;
  Marker = 'DEGREE_SIGN';

/// <summary>The fixture as bytes: CRLF line ends, the marker replaced by one cp1252 byte.</summary>
function FixtureBytes: TBytes;
begin
  var T: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2o1\fixtures\fporm3bansi_1.txt'), TEncoding.ASCII);
  T:= T.Replace(#13#10, #10).Replace(#10, #13#10);
  var Parts: TArray<string>:= T.Split([Marker]);
  var Acc: TList<Byte>:= TList<Byte>.Create;
  try
    for var I: Integer:= 0 to High(Parts) do
    begin
      if I > 0 then
        Acc.Add(AnsiByte);
      Acc.AddRange(TEncoding.ASCII.GetBytes(Parts[I]));
    end;
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

procedure TDLT2o1FpOrm3bAnsiTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2ofporm3b');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    var Fil: string:= Fx.P('src\uV161Ansi.pas');
    TFile.WriteAllBytes(Fil, FixtureBytes);
    TDLEngine.Run(['index', Fx.P('src'), '--db', Fx.Db], Fx.Work);
    var R: TDLRunResult:= TDLEngine.Run(['lint', Fil, '--db', Fx.Db, '--json'], Fx.Work);
    var Skip: string:= '';
    for var L: string in R.StdErr.Replace(#13#10, #10).Split([#10]) do
      if L.Contains('skipped') then
        Skip:= Skip + L + ' | ';
    FRec.Add('the ANSI source is not skipped by the OOA2 lane', not R.StdErr.Contains('skipped for uV161Ansi.pas'), Skip);
    var Found: TArray<TTwinFind>:= TTwinKit.FindsOf(R.StdOut);
    var Fired: Boolean:= False;
    for var F: TTwinFind in Found do
      if F.Rule = 'handler-type-never-raised' then
        Fired:= True;
    FRec.Add('POSITIVE CONTROL: handler-type-never-raised fires on the ANSI file', Fired, 'findings=' + IntToStr(Length(Found)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1FpOrm3bAnsiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1FpOrm3bAnsiTest.O1FpOrm3bAnsiCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1FpOrm3bAnsiCheck', ['the ANSI source is not skipped by the OOA2 lane', 'POSITIVE CONTROL: handler-type-never-raised fires on the ANSI file']);
  TDUnitX.RegisterTestFixture(TDLT2o1FpOrm3bAnsiTest);

end.

unit DLT.T4fs9.UbaWithRecord;

/// <summary>Twin of run_uba_with_record.ps1 (B-14 / triage A1): `with F do` on a RECORD local is not a read of F (the with-body is opaque and a with-block over a record is how its fields get filled), while `with B do` on an unassigned CLASS local and a plain unassigned Integer read are genuine used-before-assignment findings and MUST keep firing (the positive controls).</summary>
/// <remarks>Twin of run_uba_with_record.ps1. 5 checks, 1:1 with the runner (SANITY, the two POSITIVE CONTROLs, B-14, exactly 2 true positives). The fixture (uWith.pas, App.dpr, ownRoots ["."]) is written into a scratch folder, indexed with `index &lt;app&gt; --db` and linted with `lint &lt;unit&gt; --db`, both spawned; stdout and stderr merged as the runner's 2&gt;&amp;1. No real database. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_with_record.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9UbaWithRecordTest = class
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
    procedure T1UbaWithRecordCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common;

const
  UnitText =
    'unit uWith;'#13#10 +
    #13#10 +
    'interface'#13#10 +
    #13#10 +
    'type'#13#10 +
    '  TFact = record'#13#10 +
    '    Sid  : Integer;'#13#10 +
    '    Reads: string;'#13#10 +
    '  end;'#13#10 +
    #13#10 +
    '  TBox = class'#13#10 +
    '  public'#13#10 +
    '    Val: Integer;'#13#10 +
    '  end;'#13#10 +
    #13#10 +
    'procedure WithRecord(AId: Integer);'#13#10 +
    'function WithRecordRead: Integer;'#13#10 +
    'procedure WithClassUnasgn;'#13#10 +
    'function PlainUnassigned: Integer;'#13#10 +
    #13#10 +
    'implementation'#13#10 +
    #13#10 +
    'procedure Use(const A: TFact);'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'procedure WithRecord(AId: Integer);'#13#10 +
    'var'#13#10 +
    '  F: TFact;'#13#10 +
    'begin'#13#10 +
    '  with F do { MUST NOT be reported }'#13#10 +
    '  begin'#13#10 +
    '    Sid := AId;'#13#10 +
    '    Reads := '''';'#13#10 +
    '  end;'#13#10 +
    '  Use(F);'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'function WithRecordRead: Integer;'#13#10 +
    'var'#13#10 +
    '  F: TFact;'#13#10 +
    'begin'#13#10 +
    '  with F do { MUST NOT be reported }'#13#10 +
    '    Sid := 1;'#13#10 +
    '  Result := F.Sid;'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'procedure WithClassUnasgn;'#13#10 +
    'var'#13#10 +
    '  B: TBox;'#13#10 +
    'begin'#13#10 +
    '  with B do { MUST be reported: dereferences an unassigned class reference }'#13#10 +
    '    Val := 1;'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'function PlainUnassigned: Integer;'#13#10 +
    'var'#13#10 +
    '  N: Integer;'#13#10 +
    'begin'#13#10 +
    '  Result := N + 1; { MUST be reported }'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'end.'#13#10;
  DprText =
    'program App;'#13#10 +
    'uses'#13#10 +
    '  uWith in ''uWith.pas'';'#13#10 +
    'begin'#13#10 +
    '  WithRecord(1);'#13#10 +
    'end.'#13#10;

procedure TDLT4fs9UbaWithRecordTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-uba');
  try
    Fx.Put('app\uWith.pas', UnitText);
    Fx.Put('app\App.dpr', DprText);
    Fx.Put('app\_D-RAG\drag-lint-project.json', '{ "ownRoots": ["."] }');
    var Db: string:= Fx.P('app\_D-RAG\app.sqlite');
    var Src: string:= Fx.P('app\uWith.pas');
    TT3.Go(Fx, ['index', Fx.P('app'), '--db', Db]);
    var Out: string:= TT3.Go(Fx, ['lint', Src, '--db', Db]).Both;
    var Uba: TArray<string>:= nil;
    for var L: string in Out.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, 'used-before-assignment') then
        Uba:= Uba + [L];
    var UbaText: string:= string.Join(#10, Uba);
    var SrcLines: TArray<string>:= TFile.ReadAllLines(Src);
    var LineOf: TFunc<string, Integer>:= function(pPat: string): Integer
      begin
        Result:= -1;
        for var I: Integer:= 0 to High(SrcLines) do
          if TRegEx.IsMatch(SrcLines[I], pPat) then
            Exit(I + 1);
      end;
    var UbaAt: TFunc<Integer, Boolean>:= function(pLn: Integer): Boolean
      begin
        Result:= False;
        for var L: string in Uba do
          if TRegEx.IsMatch(L, ':' + IntToStr(pLn) + ':') then
            Exit(True);
      end;
    var UbaFor: TFunc<string, Integer>:= function(pName: string): Integer
      begin
        Result:= 0;
        for var L: string in Uba do
          if TRegEx.IsMatch(L, '"' + pName + '"', [roIgnoreCase]) then
            Inc(Result);
      end;

    FRec.Add('SANITY: index + lint ran and produced output', Out.Trim.Length > 0, Out);
    FRec.Add('POSITIVE CONTROL: PlainUnassigned (N: Integer read unassigned) still fires', UbaAt(LineOf('Result := N \+ 1')), UbaText);
    FRec.Add('POSITIVE CONTROL: `with B do` on an unassigned CLASS local still fires', UbaAt(LineOf('with B do')), UbaText);
    FRec.Add('B-14: `with F do` on a RECORD local is not a read (no finding for "f")', UbaFor('f') = 0, UbaText);
    FRec.Add('exactly the 2 true positives are reported', Length(Uba) = 2, UbaText);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9UbaWithRecordTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9UbaWithRecordTest.T1UbaWithRecordCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UbaWithRecordCheck', ['SANITY: index + lint ran and produced output', 'POSITIVE CONTROL: PlainUnassigned (N: Integer read unassigned) still fires',
    'POSITIVE CONTROL: `with B do` on an unassigned CLASS local still fires', 'B-14: `with F do` on a RECORD local is not a read (no finding for "f")',
    'exactly the 2 true positives are reported']);
  TDUnitX.RegisterTestFixture(TDLT4fs9UbaWithRecordTest);

end.

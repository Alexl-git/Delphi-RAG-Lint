unit DLT.T2g1.MissingDocImplSection;

/// <summary>`missing-doc` reports only the PUBLIC surface (GAP-MISSINGDOC 2026-10-29): a routine or type declared in the IMPLEMENTATION
/// section is private to the unit and is not reported; positive controls that still fire: an undocumented routine (PubNoDocFn) and an
/// undocumented type (TPubNoDoc) of the INTERFACE section; the documented PubDoc is not reported.</summary>
/// <remarks>Twin of tests\autotest\run_missing_doc_impl_section.ps1, complete (5 checks, one test each). The lint-all report file goes
/// into the scratch folder. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_missing_doc_impl_section.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MissingDocImplSectionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the lint once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure G1MissingDocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  SRC = 'unit ImplDoc;'#10#10'interface'#10#10'type'#10'  TPubNoDoc = class'#10'  end;'#10#10'/// <summary>Documented.</summary>'#10'/// <returns>One.</returns>'#10'function PubDoc: Integer;'#10 +
    'function PubNoDocFn: Integer;'#10#10'implementation'#10#10'type'#10'  TImplOnlyType = class'#10'  end;'#10#10'function ImplOnlyFn: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10#10 +
    'function PubDoc: Integer;'#10'begin'#10'  Result := ImplOnlyFn;'#10'end;'#10#10'function PubNoDocFn: Integer;'#10'begin'#10'  Result := 2;'#10'end;'#10#10'end.'#10;

procedure TDLT2g1MissingDocImplSectionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1missingdoc');
  try
    Fx.Put('src\ImplDoc.pas', SRC);
    Fx.Index(Fx.P('src'), Fx.P('impl.sqlite'));
    var Out_: string:= Fx.Run(['lint-all', '--output', Fx.P('lintall.txt'), '--db', Fx.P('impl.sqlite'), '--enable', 'missing-doc']).Out;
    var Joined: string:= '';
    for var L: string in Out_.Replace(#13#10, #10).Split([#10]) do
      if C4Rx(L, 'missing-doc') and C4Rx(L, 'Public declaration') then
        Joined:= Joined + L + #10;
    FRec.Add('positive control: interface routine PubNoDocFn reported', Joined.Contains('''PubNoDocFn'''), Joined + Out_);
    FRec.Add('positive control: interface type TPubNoDoc reported', Joined.Contains('''TPubNoDoc'''), Joined + Out_);
    FRec.Add('implementation routine ImplOnlyFn NOT reported', not Joined.ToLower.Contains('''implonlyfn'''), Joined);
    FRec.Add('implementation type TImplOnlyType NOT reported', not Joined.ToLower.Contains('''implonlytype'''), Joined);
    FRec.Add('documented PubDoc NOT reported', not Joined.ToLower.Contains('''pubdoc'''), Joined);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1MissingDocImplSectionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MissingDocImplSectionTest.G1MissingDocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1MissingDocCheck', ['positive control: interface routine PubNoDocFn reported', 'positive control: interface type TPubNoDoc reported',
    'implementation routine ImplOnlyFn NOT reported', 'implementation type TImplOnlyType NOT reported', 'documented PubDoc NOT reported']);
  TDUnitX.RegisterTestFixture(TDLT2g1MissingDocImplSectionTest);

end.

unit DLT.T4as3.ReferencedNeverSetRecordMethods;

/// <summary>Twin of run_referenced_never_set_record_methods.ps1: a member CALL on a record-typed field counts as a write for referenced-never-set, a member READ does not, and a plain never-written field still fires.</summary>
/// <remarks>Same 6 checks as the runner; one spawned `lint &lt;file&gt; --rules-dir &lt;repo rules&gt;` in text mode. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_referenced_never_set_record_methods.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReferencedNeverSetRecordMethodsTest = class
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
    procedure T1RecordMethodCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

procedure TDLT4as3ReferencedNeverSetRecordMethodsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3refrec');
  try
    Fx.Put('uRNSRec.pas', TT4.Ln(['unit uRNSRec;', 'interface', 'type', '  TGate = record', '  private', '    FTicks: Integer;', '  public', '    procedure Reset;',
      '    function Consider(APayload: Integer): Boolean;', '    function Count: Integer;', '  end;', '', '  TOwner = class', '  private', '    FViaStmt: TGate;', '    FViaCall: TGate;',
      '    FViaSelf: TGate;', '    FReadOnlyMember: TGate;', '    FNeverSet: Integer;', '  public', '    constructor Create;', '    function Tick: Boolean;', '    function Total: Integer;',
      '  end;', 'implementation', '', 'procedure TGate.Reset;', 'begin', '  FTicks := 0;', 'end;', '', 'function TGate.Consider(APayload: Integer): Boolean;', 'begin',
      '  FTicks := FTicks + APayload;', '  Result := FTicks > 0;', 'end;', '', 'function TGate.Count: Integer;', 'begin', '  Result := FTicks;', 'end;', '',
      'constructor TOwner.Create;', 'begin', '  inherited Create;', '  FViaStmt.Reset;', '  Self.FViaSelf.Reset;', 'end;', '', 'function TOwner.Tick: Boolean;', 'begin',
      '  Result := FViaCall.Consider(1);', 'end;', '', 'function TOwner.Total: Integer;', 'begin', '  Result := FReadOnlyMember.Count + FNeverSet;', 'end;', '', 'end.']));
    var Out: string:= TT43.LintText(Fx, [Fx.P('uRNSRec.pas'), '--rules-dir', TT43.Rules]);
    var Hits: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(Out, 'referenced-never-set: Field "(\w+)"') do
      Hits:= Hits + [M.Groups[1].Value];
    var Shown: string:= TTwinKit.Join(Hits);
    FRec.Add('a paren-less member call (FRec.Reset;) counts as a write', not TTwinKit.Has(Hits, 'FViaStmt'), Shown);
    FRec.Add('a member call in an expression (FRec.Consider(x)) is a write', not TTwinKit.Has(Hits, 'FViaCall'), Shown);
    FRec.Add('Self.FRec.Reset; counts as a write', not TTwinKit.Has(Hits, 'FViaSelf'), Shown);
    FRec.Add('a member READ in value position is NOT a write', TTwinKit.Has(Hits, 'FReadOnlyMember'), Shown);
    FRec.Add('a plain field nothing ever writes IS reported', TTwinKit.Has(Hits, 'FNeverSet'), Shown);
    FRec.Add('exactly two findings remain', Length(Hits) = 2, 'got ' + IntToStr(Length(Hits)) + ': ' + Shown);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReferencedNeverSetRecordMethodsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReferencedNeverSetRecordMethodsTest.T1RecordMethodCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RecordMethodCheck', ['a paren-less member call (FRec.Reset;) counts as a write', 'a member call in an expression (FRec.Consider(x)) is a write',
    'Self.FRec.Reset; counts as a write', 'a member READ in value position is NOT a write', 'a plain field nothing ever writes IS reported', 'exactly two findings remain']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReferencedNeverSetRecordMethodsTest);

end.

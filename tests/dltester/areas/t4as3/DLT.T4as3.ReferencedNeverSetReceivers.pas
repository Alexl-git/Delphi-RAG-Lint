unit DLT.T4as3.ReferencedNeverSetReceivers;

/// <summary>Twin of run_referenced_never_set_receivers.ps1: referenced-never-set counts `Result.F := x` and `Self.F := x` as writes, while a genuinely never-written field still fires.</summary>
/// <remarks>Same 4 checks as the runner; one spawned `lint &lt;file&gt; --rules-dir &lt;repo rules&gt;` in text mode, the finding names read with the runner's regex. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_referenced_never_set_receivers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReferencedNeverSetReceiversTest = class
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
    procedure T1ReceiverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

procedure TDLT4as3ReferencedNeverSetReceiversTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3refrcv');
  try
    Fx.Put('uRNS.pas', TT4.Ln(['unit uRNS;', 'interface', 'type', '  TRec = record', '  private', '    FViaResult: Boolean;', '    FViaSelf: Boolean;', '    FNeverSet: Boolean;',
      '  public', '    class function Make: TRec; static;', '    procedure Touch;', '    function Read: Boolean;', '  end;', 'implementation', 'class function TRec.Make: TRec;', 'begin',
      '  Result.FViaResult := True;', 'end;', 'procedure TRec.Touch;', 'begin', '  Self.FViaSelf := True;', 'end;', 'function TRec.Read: Boolean;', 'begin',
      '  Result := FViaResult and FViaSelf and FNeverSet;', 'end;', 'end.']));
    var Out: string:= TT43.LintText(Fx, [Fx.P('uRNS.pas'), '--rules-dir', TT43.Rules]);
    var Hits: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(Out, 'referenced-never-set: Field "(\w+)"') do
      Hits:= Hits + [M.Groups[1].Value];
    var Shown: string:= TTwinKit.Join(Hits);
    FRec.Add('Result.F := x counts as a write (class function of the type)', not TTwinKit.Has(Hits, 'FViaResult'), Shown);
    FRec.Add('Self.F := x counts as a write', not TTwinKit.Has(Hits, 'FViaSelf'), Shown);
    FRec.Add('a genuinely never-written field IS still reported', TTwinKit.Has(Hits, 'FNeverSet'), Shown);
    FRec.Add('exactly one finding remains', Length(Hits) = 1, 'got ' + IntToStr(Length(Hits)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReferencedNeverSetReceiversTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReferencedNeverSetReceiversTest.T1ReceiverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReceiverCheck', ['Result.F := x counts as a write (class function of the type)', 'Self.F := x counts as a write', 'a genuinely never-written field IS still reported',
    'exactly one finding remains']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReferencedNeverSetReceiversTest);

end.

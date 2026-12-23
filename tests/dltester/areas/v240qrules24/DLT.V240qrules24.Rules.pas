unit DLT.V240qrules24.Rules;

/// <summary>Tests of QRULES24, FP-IFDEF-TAIL: `lint &lt;file&gt;` with no index reported `Result:= Reader.Read(APattern)`
/// in DRagLint.Lint.QueryRules.pas (RegexNeedsOneOf) as used-before-assignment. Reader is a RECORD declared in the same
/// unit and Read writes every field first, so the call defines the local. With an index the store already says so
/// (TRecordMethodDefPredicate); without one the rule must read the same fact off the unit's own declarations.</summary>
/// <remarks>The fixture is one unit; the store-free run and the indexed run must report the SAME lines (parity), and
/// every case the store keeps firing (class, object, shadowed name, type not in the unit, name that is not a method of
/// the record, a field read before any call) keeps firing store-free. Category v240qrules24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>used-before-assignment: same-unit record method call, store-free and indexed.</summary>
  [TestFixture]
  [Category('v240qrules24')]
  TDLV240Qrules24Test = class
  public
    /// <summary>No index: a call of a method the same-unit record declares defines the local; the six controls
    /// still fire. RED on 2.3.0: lines of the two defining calls and the field read after Reset fire too.</summary>
    [Test] procedure RecordMethodCallDefinesLocalWithoutIndex;
    /// <summary>Control: with an index over the unit the same lines fire (the store path, unchanged).</summary>
    [Test] procedure SameLinesWithIndex;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';
  RULE = 'used-before-assignment';

/// <summary>The fixture unit uFx, one element per line; lines ending in HIT must fire.</summary>
function Fixture: TArray<string>;
begin
  Result:= [
    'unit uFx;',
    'interface',
    'implementation',
    'type',
    '  TReader = record',
    '  private',
    '    FPos: Integer;',
    '  public',
    '    Failed: Boolean;',
    '    function Read(const pText: string): Integer;',
    '    procedure Reset;',
    '  end;',
    '  TWorker = class',
    '  public',
    '    procedure Run;',
    '  end;',
    '  TOld = object',
    '    X: Integer;',
    '    procedure Init;',
    '  end;',
    '  THolder = class',
    '  public type',
    '    TTwin = class',
    '      procedure Go;',
    '    end;',
    '  end;',
    '  TTwin = record',
    '    X: Integer;',
    '    procedure Go;',
    '  end;',
    'function TReader.Read(const pText: string): Integer;',
    'begin',
    '  FPos := 1;',
    '  Failed := False;',
    '  Result := Length(pText) - FPos;',
    'end;',
    'procedure TReader.Reset;',
    'begin',
    '  FPos := 0;',
    '  Failed := False;',
    'end;',
    'procedure TWorker.Run;',
    'begin',
    'end;',
    'procedure TOld.Init;',
    'begin',
    '  X := 0;',
    'end;',
    'procedure THolder.TTwin.Go;',
    'begin',
    'end;',
    'procedure TTwin.Go;',
    'begin',
    '  X := 0;',
    'end;',
    'function RecordMethodDefines(const pText: string): Integer;',
    'var',
    '  lReader: TReader;',
    'begin',
    '  Result := lReader.Read(pText);',
    'end;',
    'function RecordMethodThenField: Boolean;',
    'var',
    '  lReader: TReader;',
    'begin',
    '  lReader.Reset;',
    '  Result := lReader.Failed;',
    'end;',
    'function RecordFieldFirst: Boolean;',
    'var',
    '  lReader: TReader;',
    'begin',
    '  Result := lReader.Failed;  ' + HIT,
    'end;',
    'procedure ClassMethodOnNil;',
    'var',
    '  lWorker: TWorker;',
    'begin',
    '  lWorker.Run;  ' + HIT,
    'end;',
    'procedure ObjectTypeStillFires;',
    'var',
    '  lOld: TOld;',
    'begin',
    '  lOld.Init;  ' + HIT,
    'end;',
    'procedure ShadowedNameStillFires;',
    'var',
    '  lTwin: TTwin;',
    'begin',
    '  lTwin.Go;  ' + HIT,
    'end;',
    'procedure UnknownTypeStillFires;',
    'var',
    '  lExt: TExternalThing;',
    'begin',
    '  lExt.Start;  ' + HIT,
    'end;',
    'procedure NotAMemberStillFires;',
    'var',
    '  lReader: TReader;',
    'begin',
    '  lReader.Missing;  ' + HIT,
    'end;',
    'end.'];
end;

// positive-control: used-before-assignment
procedure TDLV240Qrules24Test.RecordMethodCallDefinesLocalWithoutIndex;
begin
  TRuleTextFixture.Check(RULE, HIT, Fixture);
end;

// positive-control: used-before-assignment
procedure TDLV240Qrules24Test.SameLinesWithIndex;
begin
  TRuleTextFixture.Check(RULE, HIT, Fixture, ['unit uOther;', 'interface', 'implementation', 'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240Qrules24Test);

end.

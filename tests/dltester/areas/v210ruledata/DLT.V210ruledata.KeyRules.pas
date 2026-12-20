unit DLT.V210ruledata.KeyRules;

/// <summary>Tests of record-key-compared-as-bytes and mutable-dictionary-key.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruledata')]
  TDLV210KeyRulesTest = class
  public
    /// <summary>Record keys with a string, a ShortString or a hole are reported, also for a record of another unit and one
    /// with its own operators; dense and packed records, a comparer and library types are silent.</summary>
    [Test] procedure RecordKeys;
    /// <summary>A class that hashes a field with a writer or a setter is reported; one that sets it in the constructor only,
    /// and one without GetHashCode, are silent.</summary>
    [Test] procedure MutableKeys;
  end;

implementation

uses
  DLT.V210ruledata.Common;

// positive-control: record-key-compared-as-bytes
procedure TDLV210KeyRulesTest.RecordKeys;
begin
  TDataFixture.Check('record-key-compared-as-bytes', [
    'unit uFx;',
    'interface',
    'uses System.Types, System.Generics.Collections, System.Generics.Defaults, uOther;',
    'type',
    '  TText = record Name: string; Id: Integer; end;',
    '  TOps = record',
    '    Name: string;',
    '    class operator Equal(const A, B: TOps): Boolean;',
    '    function GetHashCode: Integer;',
    '  end;',
    '  TShort = record S: string[10]; end;',
    '  THole = record A: Byte; B: Integer; end;',
    '  TTail = record A: Integer; B: Byte; end;',
    '  TNested = record A: Integer; T: THole; end;',
    '  TDense = record A, B: Integer; C, D: Word; end;',
    '  TPacked = packed record A: Byte; B: Integer; end;',
    '  TPtr = record A: Byte; P: TObject; end;',
    '  TUnknown = record A: Byte; U: TSomewhere; end;',
    'procedure P(const C: IEqualityComparer<TText>; N: Integer);',
    'implementation',
    'procedure P(const C: IEqualityComparer<TText>; N: Integer);',
    'var',
    '  O: TObject;',
    'begin',
    '  O:= TDictionary<TText, Integer>.Create;  // HIT',
    '  O:= TDictionary<TText, Integer>.Create(N);  // HIT',
    '  O:= TObjectDictionary<TOps, TObject>.Create([doOwnsValues]);  // HIT',
    '  O:= THashSet<TShort>.Create;  // HIT',
    '  O:= TDictionary<THole, Integer>.Create;  // HIT',
    '  O:= TDictionary<TTail, Integer>.Create;  // HIT',
    '  O:= TDictionary<TNested, Integer>.Create;  // HIT',
    '  O:= TDictionary<TPtr, Integer>.Create;  // HIT',
    '  O:= TDictionary<TFar, Integer>.Create;  // HIT',
    '  O:= TDictionary<TText, Integer>.Create(C);',
    '  O:= TDictionary<TText, Integer>.Create(N, C);',
    '  O:= TDictionary<TDense, Integer>.Create;',
    '  O:= TDictionary<TPacked, Integer>.Create;',
    '  O:= TDictionary<TUnknown, Integer>.Create;',
    '  O:= TDictionary<TPoint, Integer>.Create;',
    '  O:= TDictionary<string, TText>.Create;',
    '  O:= TList<TText>.Create;',
    'end;',
    'end.'], [
    'unit uOther;',
    'interface',
    'type',
    '  TKind = (kA, kB);',
    '  TFar = record Kind: TKind; Size: Word; end;',
    'implementation',
    'end.']);
end;

// positive-control: mutable-dictionary-key
procedure TDLV210KeyRulesTest.MutableKeys;
begin
  TDataFixture.Check('mutable-dictionary-key', [
    'unit uFx;',
    'interface',
    'uses System.Generics.Collections;',
    'type',
    '  TWriter = class',
    '  strict private',
    '    FId: Integer;',
    '  public',
    '    function GetHashCode: Integer; override;',
    '    property Id: Integer read FId write FId;',
    '  end;',
    '  TSetter = class',
    '  strict private',
    '    FId: Integer;',
    '  public',
    '    procedure Rename(AId: Integer);',
    '    function GetHashCode: Integer; override;',
    '  end;',
    '  TFixed = class',
    '  strict private',
    '    FId: Integer;',
    '    FNote: string;',
    '  public',
    '    constructor Create(AId: Integer);',
    '    function GetHashCode: Integer; override;',
    '    property Note: string read FNote write FNote;',
    '  end;',
    '  TPlain = class',
    '  public',
    '    Id: Integer;',
    '  end;',
    'implementation',
    'function TWriter.GetHashCode: Integer;',
    'begin',
    '  Result:= FId;',
    'end;',
    'function TSetter.GetHashCode: Integer;',
    'begin',
    '  Result:= FId;',
    'end;',
    'procedure TSetter.Rename(AId: Integer);',
    'begin',
    '  FId:= AId;',
    'end;',
    'constructor TFixed.Create(AId: Integer);',
    'begin',
    '  FId:= AId;',
    'end;',
    'function TFixed.GetHashCode: Integer;',
    'begin',
    '  Result:= FId;',
    'end;',
    'procedure P;',
    'var',
    '  O: TObject;',
    'begin',
    '  O:= TDictionary<TWriter, Integer>.Create;  // HIT',
    '  O:= TObjectDictionary<TSetter, Integer>.Create([doOwnsKeys]);  // HIT',
    '  O:= TDictionary<TFixed, Integer>.Create;',
    '  O:= TDictionary<TPlain, Integer>.Create;',
    'end;',
    'end.'], [], False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210KeyRulesTest);

end.

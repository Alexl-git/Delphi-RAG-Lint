unit DLT.V319fixes.InlineHints;

/// <summary>2.19: a fix after which the compiler says H2443 (an inline routine is not expanded, its unit is not in the uses clause).</summary>
/// <remarks>Category v319fixes. unused-unit-in-uses: an inline class operator leaves no reference in the index, so the unit of a record
/// that reaches the code through a signature is a possible finding. manual-min-max: a routine that other units expand gets no System.Math.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>`lint-all` with one rule and its fix over small units.</summary>
  [TestFixture]
  [Category('v319fixes')]
  TDLV319InlineHints = class
  strict private
    FFx: TC4Fx;
    FLog: string;
    procedure Put(const pFile, pText: string);
    procedure Fix(const pRule: string);
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The fix keeps the unit of an inline operator when the code meets its record, and removes it when it does not.</summary>
    /// <param name="pDirective">The directive of the operator, or nothing.</param>
    /// <param name="pCall">The statement of the unit that lists uVal.</param>
    /// <param name="pStays">True when uVal is to stay in the uses clause.</param>
    [Test]
    [TestCase('a routine', ' inline;|Take(5)|True', '|')]
    [TestCase('a method', ' inline;|pBox.Put(5)|True', '|')]
    [TestCase('a property', ' inline;|pBox.Val := 5|True', '|')]
    [TestCase('the record is not met', ' inline;|Other(5)|False', '|')]
    [TestCase('not inline', '|Take(5)|False', '|')]
    procedure UnitOfAnInlineOperator(const pDirective, pCall: string; pStays: Boolean);
    /// <summary>The fix writes System.Math.Min only into a routine that no other unit expands.</summary>
    /// <param name="pInterface">The declaration in the interface part.</param>
    /// <param name="pFixed">True when the if is to become Min.</param>
    [Test]
    [TestCase('inline', 'function Low(pA, pB: Integer): Integer; inline;|False', '|')]
    [TestCase('inline overload', 'function Low(pA, pB: Integer): Integer; overload; inline;|False', '|')]
    [TestCase('not inline', 'function Low(pA, pB: Integer): Integer;|True', '|')]
    [TestCase('private to the unit', '|True', '|')]
    procedure MinInAnInlineRoutine(const pInterface: string; pFixed: Boolean);
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  DB = 'a.sqlite';

procedure TDLV319InlineHints.Setup;
begin
  FFx := TC4Fx.Create('v319fixesh');
end;

procedure TDLV319InlineHints.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV319InlineHints.Put(const pFile, pText: string);
begin
  FFx.Put(pFile, pText.Replace('~', EOL));
end;

procedure TDLV319InlineHints.Fix(const pRule: string);
begin
  var Indexed: TC4Res := FFx.Run(['index', FFx.P('.'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, Indexed.Code, Indexed.Out);
  FLog := FFx.Run(['lint-all', '--db', FFx.P(DB), '--library-db', 'none', '--rule', pRule, '--enable', pRule, '--fix', '--no-backup',
    '--no-compile-gate', '--apply']).Out;
end;

procedure TDLV319InlineHints.UnitOfAnInlineOperator(const pDirective, pCall: string; pStays: Boolean);
begin
  Put('uVal.pas', 'unit uVal;~interface~type~  TVal = record~    V: Integer;~    class operator Implicit(const pA: Integer): TVal;' + pDirective +
    '~  end;~implementation~class operator TVal.Implicit(const pA: Integer): TVal;~begin~  Result.V := pA;~end;~end.~');
  Put('uApi.pas', 'unit uApi;~interface~uses~  uVal;~type~  TBox = class~  private~    FVal: TVal;~  public~    procedure Put(const pVal: TVal);~' +
    '    property Val: TVal read FVal write FVal;~  end;~procedure Take(const pVal: TVal);~procedure Other(pVal: Integer);~implementation~' +
    'procedure TBox.Put(const pVal: TVal);~begin~  FVal := pVal;~end;~procedure Take(const pVal: TVal);~begin~  Writeln(pVal.V);~end;~' +
    'procedure Other(pVal: Integer);~begin~  Writeln(pVal);~end;~end.~');
  Put('uHost.pas', 'unit uHost;~interface~uses~  uVal,~  uApi;~procedure Run(pBox: TBox);~implementation~procedure Run(pBox: TBox);~begin~  ' + pCall +
    ';~end;~end.~');
  Fix('unused-unit-in-uses');
  Assert.AreEqual(pStays, FFx.Text('uHost.pas').Contains('uVal'), FLog);
end;

procedure TDLV319InlineHints.MinInAnInlineRoutine(const pInterface: string; pFixed: Boolean);
begin
  Put('uLow.pas', 'unit uLow;~interface~' + pInterface + '~implementation~function Low(pA, pB: Integer): Integer;~var~  Smaller: Integer;~begin~  if pA < pB then~    Smaller := pA~' +
    '  else~    Smaller := pB;~  Result := Smaller;~end;~end.~');
  Fix('manual-min-max');
  Assert.AreEqual(pFixed, FFx.Text('uLow.pas').Contains('System.Math.Min(pA, pB)'), FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV319InlineHints);

end.

unit DLT.V260xfp262.UnitCase;

/// <summary>MISSUSES26: unit-missing-from-uses finds a unit written in another letter case in a uses clause, also when
/// another symbol is spelled exactly like the entry. The missing unit of such a file is reported, and the cycle that
/// adding it would close through such an entry is named in the message. A used unit the index does not hold still
/// silences the file, and a missing unit without a cycle is reported without the warning.</summary>
/// <remarks>The exact-case lookup answers other spellings only when no symbol has the entry's own, so the fixture
/// declares constants spelled UHELP and UMIDDLE.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The unit-name letter-case checks of unit-missing-from-uses.</summary>
  [TestFixture]
  [Category('v260xfp262')]
  TDLTV260UnitCaseTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260UnitCaseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule  = 'unit-missing-from-uses';
  CCycle = 'this creates a uses cycle';
  CIds: array[0..5] of string = (
    'both indexes exit 0',
    'a file that uses a unit in another letter case is judged',
    'the cycle through a unit in another letter case is named',
    'PC: a missing unit without a cycle fires without the warning',
    'PC: a cycle through units in their own case is named',
    'NEG: a used unit that is not indexed silences the file');

{ a unit of two uses clauses, a declaration block and one routine with a local of type pType }
function UnitText(const pName, pIntfUses, pDecl, pImplUses, pType: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10'interface'#13#10 + pIntfUses + #13#10 + pDecl + #13#10'implementation'#13#10 +
    pImplUses + #13#10;
  if pType <> '' then
    Result:= Result + 'procedure Go;'#13#10'var'#13#10'  X: ' + pType + ';'#13#10'begin'#13#10'end;'#13#10;
  Result:= Result + 'end.'#13#10;
end;

procedure TDLTV260UnitCaseTest.SetupFixture;
const
  CDecl = 'type'#13#10'  %s = class'#13#10'  end;';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260missuses');
  try
    Fx.Put('lib\System.pas', UnitText('System', '', '', '', ''));
    Fx.Put('src\uShout.pas', UnitText('uShout', '', 'const'#13#10'  UHELP = 1;'#13#10'  UMIDDLE = 2;', '', ''));
    Fx.Put('src\uHelp.pas', UnitText('uHelp', '', '', '', ''));
    Fx.Put('src\uDecl.pas', UnitText('uDecl', '', Format(CDecl, ['TThing']), '', ''));
    Fx.Put('src\uLoopDecl.pas', UnitText('uLoopDecl', '', Format(CDecl, ['TLoop']), 'uses UMIDDLE;', ''));
    Fx.Put('src\uMiddle.pas', UnitText('uMiddle', '', '', 'uses uLoopUser;', ''));
    Fx.Put('src\uPlainDecl.pas', UnitText('uPlainDecl', '', Format(CDecl, ['TPlain']), 'uses uPlainUser;', ''));
    Fx.Put('src\uCaseUser.pas', UnitText('uCaseUser', 'uses UHELP;', '', '', 'TThing'));
    Fx.Put('src\uLoopUser.pas', UnitText('uLoopUser', 'uses uHelp;', '', '', 'TLoop'));
    Fx.Put('src\uPlainUser.pas', UnitText('uPlainUser', 'uses uHelp;', '', '', 'TPlain'));
    Fx.Put('src\uFreeUser.pas', UnitText('uFreeUser', 'uses uHelp;', '', '', 'TThing'));
    Fx.Put('src\uGapUser.pas', UnitText('uGapUser', 'uses uNotIndexed;', '', '', 'TThing'));
    var LibRc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]).ExitCode;
    var SrcRc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.P('proj.sqlite')]).ExitCode;
    FRec.Add(CIds[0], (LibRc = 0) and (SrcRc = 0), Format('library %d, project %d', [LibRc, SrcRc]));
    var Text: string:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.P('proj.sqlite'), '--library-db', Fx.P('lib.sqlite'), '--rule', CRule]).StdOut;
    var Row: TFunc<string, string>:=
      function(pUnit: string): string
      begin
        Result:= '';
        for var L: string in Text.Split([#10]) do
          if L.Contains(CRule) and L.Contains(pUnit + '.pas:') then Exit(L);
      end;
    FRec.Add(CIds[1], Row('uCaseUser').Contains('is declared in unit uDecl'), Text);
    FRec.Add(CIds[2], Row('uLoopUser').Contains('is declared in unit uLoopDecl') and Row('uLoopUser').Contains(CCycle), Text);
    FRec.Add(CIds[3], Row('uFreeUser').Contains('is declared in unit uDecl') and not Row('uFreeUser').Contains(CCycle), Text);
    FRec.Add(CIds[4], Row('uPlainUser').Contains(CCycle), Text);
    FRec.Add(CIds[5], Row('uGapUser') = '', Text);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260UnitCaseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260UnitCaseTest.V260UnitCaseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260UnitCaseCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLTV260UnitCaseTest);

end.

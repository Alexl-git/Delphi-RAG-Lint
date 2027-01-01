unit DLT.V318fixes.EventWords;

/// <summary>2.18: the words of stored event code: a name with letters outside ASCII is one word.</summary>
/// <remarks>White-box: links src\sql\DRagLint.FieldRepo.EventSide.pas. Category v318fixes.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>FirstUse, OuterNames and EventOuterNames with names outside ASCII.</summary>
  [TestFixture]
  [Category('v318fixes')]
  TDLV318EventWords = class
  public
    /// <summary>The whole name is returned, not its ASCII pieces; the positive control is a name of ASCII letters.</summary>
    [Test] procedure OuterNamesAreWhole;
    /// <summary>A name that only contains the name of a user interface routine is no use of it; the routine itself is.</summary>
    [Test] procedure PieceOfANameIsNoUiUse;
    /// <summary>A name the code declares counts as declared when it is used with another capital letter outside ASCII.</summary>
    [Test] procedure DeclaredInOtherCase;
    /// <summary>A hard space stands between two words, as for the compiler.</summary>
    [Test] procedure HardSpaceIsABlank;
    /// <summary>A routine of the form's unit is found by its whole name, in any case; its ASCII piece is no word of the unit.</summary>
    [Test] procedure RoutineOfTheUnit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DRagLint.FieldRepo.EventUiUse,
  DRagLint.FieldRepo.EventSide;

const
  U_SMALL = #$00FC;
  U_CAPITAL = #$00DC;
  HARD_SPACE = #$00A0;

function UiNames: TFrUiNames;
begin
  Result := Default(TFrUiNames);
  Result.Routines := ['ShowMessage'];
  Result.Members := ['Canvas'];
end;

procedure TDLV318EventWords.OuterNamesAreWhole;
begin
  Assert.AreEqual('Pr' + U_SMALL + 'fe,Table', string.Join(',', EventOuterNames('Pr' + U_SMALL + 'fe(Table);')));
  Assert.AreEqual('Pr' + U_SMALL + 'fe', string.Join(',', OuterNames('Pr' + U_SMALL + 'fe;')));
  Assert.AreEqual('Check,Table', string.Join(',', EventOuterNames('Check(Table);')));
end;

procedure TDLV318EventWords.PieceOfANameIsNoUiUse;
begin
  Assert.AreEqual('', UiNames.FirstUse('ShowMessage' + U_SMALL + ';'));
  Assert.AreEqual('', UiNames.FirstUse(U_SMALL + 'Canvas := 1;'));
  Assert.AreEqual('ShowMessage', UiNames.FirstUse('ShowMessage(1);'));
  Assert.AreEqual('Canvas', UiNames.FirstUse('Canvas := 1;'));
end;

procedure TDLV318EventWords.DeclaredInOtherCase;
begin
  Assert.AreEqual('var,Integer', string.Join(',', EventOuterNames('var ' + U_SMALL + 'b: Integer; ' + U_CAPITAL + 'b := 1;')));
end;

procedure TDLV318EventWords.HardSpaceIsABlank;
begin
  Assert.AreEqual('ShowMessage', UiNames.FirstUse('ShowMessage' + HARD_SPACE + '(1);'));
  Assert.AreEqual('A,B', string.Join(',', EventOuterNames('A;' + HARD_SPACE + 'B;')));
end;

procedure TDLV318EventWords.RoutineOfTheUnit;
var
  VDir, VFile, VText: string;
  VUnit: TFrUnitRoutines;
begin
  VDir := TDLWorkDir.New('v318words');
  try
    VFile := TPath.Combine(VDir, 'uA.pas');
    TFile.WriteAllText(VFile, 'unit uA; interface implementation'#13#10'procedure Pr' + U_SMALL + 'fe; begin ShowMessage(1); end;'#13#10'procedure Plain; begin end;'#13#10'end.', TEncoding.UTF8);
    VUnit := TFrUnitRoutines.Create(VFile, '');
    try
      Assert.IsTrue(VUnit.TryRoutine('Plain', VText), 'Plain');
      Assert.IsTrue(VUnit.TryRoutine('PR' + U_CAPITAL + 'FE', VText), 'the routine');
      Assert.IsTrue(VUnit.HasWord('pr' + U_SMALL + 'fe'), 'the word');
      Assert.IsFalse(VUnit.HasWord('Pr'), 'a piece');
    finally
      VUnit.Free;
    end;
  finally
    TDLWorkDir.Drop(VDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV318EventWords);

end.

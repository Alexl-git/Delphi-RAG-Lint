unit DLT.T4ds5.UnusedUnitDfmInstantiation;

/// <summary>Twin of run_unused_unit_dfm_instantiation.ps1: a class instantiated only by the sibling .dfm counts as a use of the unit that declares it: with the .pas naming TMyWidget nowhere, unused-unit-in-uses does not report uWidgets, still reports the genuinely dead uDeadImport, and the .dfm component symbol carries TMyWidget in its signature (the control that the fixture indexes the DFM).</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner Check names). Spawned engine; fixture (3 units + dfm) written in Delphi; lint-all and sql results read from --output files. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_unit_dfm_instantiation.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedUnitDfmInstantiationTest = class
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
    procedure T1UnusedUnitDfmInstantiationCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  System.JSON;

const
  IDS: array[0..3] of string = (
    'control: the rule ran and reported something',
    'control: the .dfm component symbol carries TMyWidget in `signature`',
    'a unit instantiated ONLY by the sibling .dfm is NOT reported',
    'POSITIVE CONTROL: a genuinely dead import in the same unit IS reported');


procedure TDLT4ds5UnusedUnitDfmInstantiationTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedunitdf');
  try
    TT5.Put(Fx, 'prj\uWidgets.pas', TT5.Src(['unit uWidgets;', '', 'interface', '', 'uses', '  System.Classes;', '', 'type',
      '  TMyWidget = class(TComponent)', '  public', '    procedure Poke;', '  end;', '', 'implementation', '',
      'procedure TMyWidget.Poke;', 'begin', 'end;', '', 'end.']));
    TT5.Put(Fx, 'prj\uDeadImport.pas', TT5.Src(['unit uDeadImport;', '', 'interface', '', 'type', '  TNeverUsed = class', '  public',
      '    procedure Nothing;', '  end;', '', 'implementation', '', 'procedure TNeverUsed.Nothing;', 'begin', 'end;', '', 'end.']));
    TT5.Put(Fx, 'prj\uMainForm.pas', TT5.Src(['unit uMainForm;', '', 'interface', '', 'uses', '  System.Classes, uWidgets, uDeadImport;',
      '', 'type', '  TfrmMain = class(TComponent)', '  end;', '', 'implementation', '', 'end.']));
    TT5.Put(Fx, 'prj\uMainForm.dfm', TT5.Src(['object frmMain: TfrmMain', '  Left = 0', '  Top = 0', '  Caption = ''Main''',
      '  object Widget1: TMyWidget', '    Left = 8', '    Top = 8', '  end', 'end']));
    var Db: string:= Fx.P('p.sqlite');
    var Rep: string:= Fx.P('rep.txt');
    TT5.Both(Fx, ['index', Fx.P('prj'), '--db', Db, '--quiet']);
    TT5.Both(Fx, ['lint-all', '--db', Db, '--output', Rep]);
    var Uuiu: TArray<string>:= (if TFile.Exists(Rep) then TT5.Grep(TFile.ReadAllText(Rep), 'unused-unit-in-uses') else nil);
    var Joined: string:= string.Join(#10, Uuiu);
    FRec.Add(IDS[0], Length(Uuiu) > 0, 'unused-unit-in-uses lines=' + IntToStr(Length(Uuiu)));
    var SymJson: string:= Fx.P('dfmsyms.json');
    TT5.Both(Fx, ['sql', '--db', Db, '--format', 'json', '--output', SymJson, '--query',
      'SELECT s.kind, s.signature FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%.dfm''']);
    var Sigs: string:= '';
    var HasWidget: Boolean:= False;
    if TFile.Exists(SymJson) then
    begin
      var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(SymJson));
      try
        var RowsV: TJSONValue:= (if Doc is TJSONObject then TJSONObject(Doc).GetValue('rows') else nil);
        if RowsV is TJSONArray then
          for var R: TJSONValue in TJSONArray(RowsV) do
            if (R is TJSONArray) and (TJSONArray(R).Count > 1) then
            begin
              var S: string:= TJSONArray(R).Items[1].Value;
              Sigs:= Sigs + S + ',';
              if S = 'TMyWidget' then
                HasWidget:= True;
            end;
      finally
        Doc.Free;
      end;
    end;
    FRec.Add(IDS[1], HasWidget, 'signatures=' + Sigs);
    FRec.Add(IDS[2], not TT5.Rx(Joined, 'uWidgets'), 'TMyWidget appears only in uMainForm.dfm: ' + Joined);
    FRec.Add(IDS[3], TT5.Rx(Joined, 'uDeadImport'), Joined);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedUnitDfmInstantiationTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedUnitDfmInstantiationTest.T1UnusedUnitDfmInstantiationCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedUnitDfmInstantiationCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedUnitDfmInstantiationTest);

end.
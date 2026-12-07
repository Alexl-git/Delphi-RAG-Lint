unit DLT.T4as1.ImplicitSelfInheritedCrossUnit;

/// <summary>Twin of run_implicit_self_inherited_cross_unit.ps1 (E4): a bare read/write of an inherited member inside a method binds to the ancestor's field / property across units (two units up, nested routine, generic descendant, form inheritance with a DFM), a local shadow binds to the local, and nothing in the leaf unit binds to an unrelated class's same-named field.</summary>
/// <remarks>Same 16 checks as the runner (3 form lines, 8 deeper shapes, 4 no-wrong-edge, 1 leak control). Fixtures are the runner's units written line for line (line numbers are asserted); the index is built through a manifest (`index --all --config ... --only SecE4 --jobs 1`) as the runner does; the engine is SPAWNED. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_implicit_self_inherited_cross_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1ImplicitSelfInheritedCrossUnitTest = class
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
    procedure T1InheritedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.T4as1.Common;

var
  GRows: string;

/// <summary>Whether the refs dump holds file|line|kind|name|target on a line of its own.</summary>
function HasRef(const pFile: string; pLine: Integer; const pKind, pName, pTarget: string): Boolean;
begin
  Result:= TRegEx.IsMatch(GRows, '(?m)^\s*' + TRegEx.Escape(pFile + '|' + IntToStr(pLine) + '|' + pKind + '|' + pName + '|' + pTarget) + '\s*$');
end;

/// <summary>The dump lines of a file/line mentioning a name (failure detail).</summary>
function ShowRef(const pFile: string; pLine: Integer; const pName: string): string;
begin
  Result:= '';
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= GRows;
    for var S: string in Ls do
      if S.TrimLeft.StartsWith(pFile + '|' + IntToStr(pLine) + '|') and S.Contains('|' + pName + '|') then
        Result:= Result + S + ' ; ';
  finally
    Ls.Free;
  end;
end;

procedure TDLT4as1ImplicitSelfInheritedCrossUnitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1e4inh');
  try
    Fx.Put('src\uE4Base.pas', TT4.Ln(['unit uE4Base;', 'interface', 'type', '  TE4Label = class', '  public', '    Caption: string;', '  end;', '  TE4Base = class', '  protected',
      '    FCount: Integer;', '    Label1: TE4Label;', '  public', '    Tag: Integer;', '  end;', '  TE4Other = class', '  public', '    FCount: Integer;', '    procedure Own;', '  end;',
      'implementation', 'procedure TE4Other.Own;', 'begin', '  FCount := 1;', 'end;', 'end.']));
    Fx.Put('src\uE4Mid.pas', TT4.Ln(['unit uE4Mid;', 'interface', 'uses uE4Base;', 'type', '  TE4Mid = class(uE4Base.TE4Base)', '    Label2: TE4Label;', '  private', '    FMid: Integer;',
      '  public', '    property Mid: Integer read FMid;', '  end;', 'implementation', 'end.']));
    Fx.Put('src\uE4Leaf.pas', TT4.Ln(['unit uE4Leaf;', 'interface', 'procedure Free1;', 'implementation', 'uses uE4Base, uE4Mid;', 'type', '  TE4Leaf = class(TE4Mid)', '  public',
      '    procedure Run;', '    procedure Shadow;', '  end;', '  TE4Gen<T> = class(TE4Base)', '    procedure G;', '  end;', 'procedure TE4Leaf.Run;', '  procedure Inner;', '  begin',
      '    Tag := FCount;', '  end;', 'var', '  N: Integer;', 'begin', '  N := FCount;', '  Label2.Caption := ''y'';', '  N := Mid;', '  Label1.Caption := ''z'';', '  FCount := N;',
      '  Inner;', 'end;', 'procedure TE4Leaf.Shadow;', 'var', '  FCount: Integer;', 'begin', '  FCount := 0;', '  Tag := FCount;', 'end;', 'procedure TE4Gen<T>.G;', 'begin',
      '  Tag := FCount;', 'end;', 'procedure Free1;', 'begin', 'end;', 'end.']));
    Fx.Put('src\Desc1.pas', TT4.Ln(['unit Desc1;', 'interface', 'uses Vcl.Forms, Vcl.StdCtrls, System.Classes;', 'type', '  TDesc1Form = class(TForm)', '    Label1: TLabel;',
      '  private', '  public', '  end;', 'implementation', '{$R *.dfm}', 'end.']));
    Fx.Put('src\Desc1.dfm', TT4.Ln(['object Desc1Form: TDesc1Form', '  Caption = ''One''', '  object Label1: TLabel', '    Caption = ''L''', '  end', 'end']));
    Fx.Put('src\Desc2.pas', TT4.Ln(['unit Desc2;', 'interface', 'uses Vcl.Forms, Desc1;', 'type', '  TDesc2Form = class(TDesc1Form)', '    procedure FormCreate(Sender: TObject);', '  end;',
      'implementation', '{$R *.dfm}', 'procedure TDesc2Form.FormCreate(Sender: TObject);', 'var', '  S: string;', 'begin', '  Label1.Caption:= ''Two'';', '  S:= Label1.Caption;',
      '  if Label1 = nil then Exit;', 'end;', 'end.']));
    Fx.Put('src\Desc2.dfm', TT4.Ln(['inherited Desc2Form: TDesc2Form', '  inherited Label1: TLabel', '    Caption = ''Two''', '  end', 'end']));
    Fx.Put('manifest.drag-lint.json', '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecE4", "db": "e4.sqlite", "include": ["src"] } ] }'#10'}');
    TT4.Go(Fx, ['index', '--all', '--config', Fx.P('manifest.drag-lint.json'), '--only', 'SecE4', '--jobs', '1']);
    var Db: string:= Fx.P('out\e4.sqlite');
    GRows:= TT4.Go(Fx, ['sql', '--db', Db, '--query', 'select substr(f.path, length(rtrim(f.path, replace(f.path, ''\'', ''''))) + 1) || ''|'' || r.start_line || ''|'' || r.kind || ''|'' || r.name_text || ''|'' || ' +
      'coalesce(s.kind || '':'' || s.qualified_name, ''NULL'') from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id ' +
      'where r.kind in (''read'', ''write'') and coalesce(r.receiver_text, '''') = ''''']).Both;

    for var Ln: Integer in [14, 15, 16] do  // dl:ok magic-literal@df6f -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
      FRec.Add('Desc2.pas:' + IntToStr(Ln) + ' Label1 -> field Desc1.TDesc1Form.Label1', HasRef('Desc2.pas', Ln, 'read', 'Label1', 'field:Desc1.TDesc1Form.Label1'), ShowRef('Desc2.pas', Ln, 'Label1'));
    FRec.Add('nested routine: Tag write (18)', HasRef('uE4Leaf.pas', 18, 'write', 'Tag', 'field:uE4Base.TE4Base.Tag'), ShowRef('uE4Leaf.pas', 18, 'Tag'));  // dl:ok large-magic-number@ee41 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('nested routine: FCount read (18)', HasRef('uE4Leaf.pas', 18, 'read', 'FCount', 'field:uE4Base.TE4Base.FCount'), ShowRef('uE4Leaf.pas', 18, 'FCount'));  // dl:ok large-magic-number@578f -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('two units up via implementation uses: FCount read (23)', HasRef('uE4Leaf.pas', 23, 'read', 'FCount', 'field:uE4Base.TE4Base.FCount'), ShowRef('uE4Leaf.pas', 23, 'FCount'));  // dl:ok large-magic-number@168f -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('published field, unit-qualified heritage: Label2 read (24)', HasRef('uE4Leaf.pas', 24, 'read', 'Label2', 'field:uE4Mid.TE4Mid.Label2'), ShowRef('uE4Leaf.pas', 24, 'Label2'));
    FRec.Add('inherited property: Mid read (25)', HasRef('uE4Leaf.pas', 25, 'read', 'Mid', 'property:uE4Mid.TE4Mid.Mid'), ShowRef('uE4Leaf.pas', 25, 'Mid'));  // dl:ok large-magic-number@6c9b -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('two units up: Label1 read (26)', HasRef('uE4Leaf.pas', 26, 'read', 'Label1', 'field:uE4Base.TE4Base.Label1'), ShowRef('uE4Leaf.pas', 26, 'Label1'));  // dl:ok large-magic-number@e37d -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('FCount write (27)', HasRef('uE4Leaf.pas', 27, 'write', 'FCount', 'field:uE4Base.TE4Base.FCount'), ShowRef('uE4Leaf.pas', 27, 'FCount'));  // dl:ok large-magic-number@a247 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('generic descendant: FCount read (39)', HasRef('uE4Leaf.pas', 39, 'read', 'FCount', 'field:uE4Base.TE4Base.FCount'), ShowRef('uE4Leaf.pas', 39, 'FCount'));  // dl:ok large-magic-number@b822 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('local shadow: FCount write (34) -> the LOCAL', HasRef('uE4Leaf.pas', 34, 'write', 'FCount', 'local_var:uE4Leaf.TE4Leaf.Shadow.FCount'), ShowRef('uE4Leaf.pas', 34, 'FCount'));  // dl:ok large-magic-number@90ce -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('local shadow: FCount read (35) -> the LOCAL', HasRef('uE4Leaf.pas', 35, 'read', 'FCount', 'local_var:uE4Leaf.TE4Leaf.Shadow.FCount'), ShowRef('uE4Leaf.pas', 35, 'FCount'));  // dl:ok large-magic-number@add6 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('beside it, Tag write (35) is still the inherited field', HasRef('uE4Leaf.pas', 35, 'write', 'Tag', 'field:uE4Base.TE4Base.Tag'), ShowRef('uE4Leaf.pas', 35, 'Tag'));  // dl:ok large-magic-number@0128 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('unrelated class: TE4Other.FCount write (23 of uE4Base) -> its OWN field', HasRef('uE4Base.pas', 23, 'write', 'FCount', 'field:uE4Base.TE4Other.FCount'), ShowRef('uE4Base.pas', 23, 'FCount'));  // dl:ok large-magic-number@ec6a -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    var Leak: string:= '';
    var Ls: TStringList:= TStringList.Create;
    try
      Ls.Text:= GRows;
      for var S: string in Ls do
        if S.TrimLeft.StartsWith('uE4Leaf.pas|') and S.Contains('TE4Other') then
          Leak:= Leak + S + ' ; ';
    finally
      Ls.Free;
    end;
    FRec.Add('no uE4Leaf ref binds to the unrelated TE4Other', Leak = '', Leak);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1ImplicitSelfInheritedCrossUnitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1ImplicitSelfInheritedCrossUnitTest.T1InheritedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InheritedCheck', ['Desc2.pas:14 Label1 -> field Desc1.TDesc1Form.Label1', 'Desc2.pas:15 Label1 -> field Desc1.TDesc1Form.Label1', 'Desc2.pas:16 Label1 -> field Desc1.TDesc1Form.Label1',
    'nested routine: Tag write (18)', 'nested routine: FCount read (18)', 'two units up via implementation uses: FCount read (23)', 'published field, unit-qualified heritage: Label2 read (24)',
    'inherited property: Mid read (25)', 'two units up: Label1 read (26)', 'FCount write (27)', 'generic descendant: FCount read (39)', 'local shadow: FCount write (34) -> the LOCAL',
    'local shadow: FCount read (35) -> the LOCAL', 'beside it, Tag write (35) is still the inherited field', 'unrelated class: TE4Other.FCount write (23 of uE4Base) -> its OWN field',
    'no uE4Leaf ref binds to the unrelated TE4Other']);
  TDUnitX.RegisterTestFixture(TDLT4as1ImplicitSelfInheritedCrossUnitTest);

end.

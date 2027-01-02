unit DLT.V320index.LibraryForms;

/// <summary>2.20 INDEX320: a form that a library holds twice (under source and under lib) is indexed once.</summary>
/// <remarks>Category v320index. A private engine copy with its own manifest: one library section over two small folders.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One small library, indexed twice; every check reads one answer.</summary>
  [TestFixture]
  [Category('v320index')]
  TDLTV320indexLibraryFormsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes and indexes the library and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V320indexLibraryFormsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4cs1.Common;

const
  RUN_MS  = 120000;
  OUT_CHARS   = 3000;
  CAPTION = 'Quagga';

function FormText(const ACaption: string): string;
begin
  Result:= string.Join(#13#10, ['object FLog: TFLog', '  object BtnOk: TButton', '    Caption = ''' + ACaption + '''', '  end', 'end', '']);
end;

procedure TDLTV320indexLibraryFormsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v320libforms');
  try
    var Engine: string:= TT4cs1.EngineCopy(Fx, 'eng');
    Fx.Put('src\uLog.pas', string.Join(#13#10, ['unit uLog;', 'interface', 'type', '  TFLog = class', '    BtnOk: TObject;', '  end;', 'implementation', 'end.', '']));
    Fx.Put('src\uLog.dfm', FormText(CAPTION));
    Fx.Put('lib\uLog.dfm', FormText(CAPTION));
    Fx.Put('lib\de\uLog.dfm', FormText(CAPTION + ' DE'));
    Fx.Put('lib\uAlone.dfm', FormText('Okapi'));
    Fx.Put('lib\de\uAlone.dfm', FormText('Okapi'));
    Fx.Put('lib\uSame.dfm', FormText(CAPTION));
    { lib stands first, as in the library path of Delphi }
    Fx.Put('eng\drag-lint.json', '{ "settings": { "defaultPlatform": "FakeA", "maxJobs": 1 }, "indexes": { "outDir": "' + Fx.P('db').Replace('\', '/') +
      '", "sections": [ { "name": "Library", "db": "lib-{platform}.sqlite", "source": "registry-libraries", "platforms": ["FakeA"], "include": ["' +
      Fx.P('lib').Replace('\', '/') + '", "' + Fx.P('src').Replace('\', '/') + '"] } ] } }');
    var Run: TFunc<TArray<string>, string>:=
      function(AArgs: TArray<string>): string
      begin
        Result:= TDLProcess.Run(Engine, AArgs, Fx.Work, RUN_MS).Both;
      end;
    var Files: TFunc<string>:=
      function: string
      begin
        Result:= Run(['sql', '--db', Fx.P('db\lib-FakeA.sqlite'), '--query', 'SELECT ''['' || path || '']'' AS r FROM files ORDER BY path']);
      end;
    var Said : string:= Run(['index', '--all', '--jobs', '1']);
    var Shown: string:= Files();
    FRec.Add('form-beside-its-unit-stays', Shown.Contains('\src\uLog.dfm]'), Copy(Shown + Said, 1, OUT_CHARS));
    FRec.Add('equal-form-left-out', Shown.Contains('[') and not Shown.Contains('\lib\uLog.dfm]'), Copy(Shown, 1, OUT_CHARS));
    FRec.Add('translated-form-stays', Shown.Contains('\lib\de\uLog.dfm]'), Copy(Shown, 1, OUT_CHARS));
    FRec.Add('equal-forms-without-a-unit-once', Shown.Contains('\lib\uAlone.dfm]') and not Shown.Contains('\lib\de\uAlone.dfm]'), Copy(Shown, 1, OUT_CHARS));
    FRec.Add('equal-content-of-another-name-stays', Shown.Contains('\lib\uSame.dfm]'), Copy(Shown, 1, OUT_CHARS));
    FRec.Add('run-names-the-copies', Said.Contains('2 equal copies of a form left out'), Copy(Said, 1, OUT_CHARS));
    Fx.Put('lib\uLog.dfm', FormText('Zebra'));
    Run(['index', '--all', '--jobs', '1']);
    Shown:= Files();
    FRec.Add('changed-copy-comes-in', Shown.Contains('\lib\uLog.dfm]'), Copy(Shown, 1, OUT_CHARS));
    Fx.Put('lib\uLog.dfm', FormText(CAPTION));
    Run(['index', '--all', '--jobs', '1']);
    Shown:= Files();
    FRec.Add('equal-again-goes-out', Shown.Contains('\src\uLog.dfm]') and not Shown.Contains('\lib\uLog.dfm]'), Copy(Shown, 1, OUT_CHARS));
    Said:= Fx.Run(['index', Fx.P('lib'), '--db', Fx.P('t.sqlite'), '--library-db', 'none']).Out;
    FRec.Add('a-folder-of-a-project-keeps-all', Said.Contains('Files: 5'), Copy(Said, 1, OUT_CHARS));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV320indexLibraryFormsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV320indexLibraryFormsTest.V320indexLibraryFormsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V320indexLibraryFormsCheck', ['form-beside-its-unit-stays', 'equal-form-left-out', 'translated-form-stays', 'equal-forms-without-a-unit-once',
    'equal-content-of-another-name-stays', 'run-names-the-copies', 'changed-copy-comes-in', 'equal-again-goes-out', 'a-folder-of-a-project-keeps-all']);
  TDUnitX.RegisterTestFixture(TDLTV320indexLibraryFormsTest);

end.

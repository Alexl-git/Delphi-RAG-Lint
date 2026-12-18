unit DLT.V170t.Recv;

/// <summary>Shared helper of the four recv-undecidable twins of lane TESTCONVT (run_recv_agreed_visible, run_recv_helper_receivers,
/// run_recv_intrinsic_latebound, run_recv_undecidable_classes): the fixture sources of the runner (the `W $lib|$app 'name' @'...'@` here-strings,
/// stored as tests\dltester\areas\v170btestconvt\fixtures\&lt;prefix&gt;_&lt;lib|app&gt;_&lt;file&gt;.fix), the library + project index of the runner, and the
/// call-site rows it reads back through the `sql` verb.</summary>
/// <remarks>The engine is run through TC4Fx (in-process or exe mode). Each call site is read with the runner's own SELECT, in the engine's row order, and
/// the first row matching file / receiver / name wins (the runner's `Select-Object -First 1`). Not thread-safe. Category v170btestconvt.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common;

type
  /// <summary>One call-site row of the sql read: every column any of the four runners reads.</summary>
  TRecvSite = record
    /// <summary>File name without extension (empty when the query does not select the path).</summary>
    FileName: string;
    /// <summary>refs.receiver_text.</summary>
    Rcv: string;
    /// <summary>refs.name_text.</summary>
    Name: string;
    /// <summary>refs.external_target ('' when null).</summary>
    Ext: string;
    /// <summary>Qualified name of the call-edge target symbol ('' when none).</summary>
    Edge: string;
    /// <summary>refs.kind (empty when the query does not select it).</summary>
    Kind: string;
    /// <summary>refs.external_kind ('' when null; empty when the query does not select it).</summary>
    XK: string;
    /// <summary>True when the row exists (a site lookup that found nothing answers False).</summary>
    Found: Boolean;
  end;

  /// <summary>The scratch folder of one recv runner: lib and app sources, both indexes, the site rows.</summary>
  TRecvFx = class
  strict private
    FFx: TC4Fx;
    FRows: TArray<TRecvSite>;
    FIndexLog: string;
    FLibOk: Boolean;
    FAppOk: Boolean;
    function SiteRows(const pQuery: string; pShape: Integer): TArray<TRecvSite>;
  public
    /// <summary>Writes the fixtures of one runner into lib\ and app\ of a fresh scratch folder.</summary>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pPrefix">Fixture file prefix (agr, hlp, int, und).</param>
    constructor Create(const pTag, pPrefix: string);
    /// <summary>Frees the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>`index lib --db lib.sqlite`, then `index --project app\App.dpr --db app.sqlite --library-db lib.sqlite`, as the runner.</summary>
    procedure IndexBoth;
    /// <summary>Reads the call sites with the runner's own query.</summary>
    /// <param name="pShape">1 = start_line, receiver, name, external, edge, path (helper, undecidable); 2 = path, receiver, name, external (agreed);
    /// 3 = receiver, name, external, edge, kind, external_kind (intrinsic).</param>
    procedure ReadSites(pShape: Integer);
    /// <summary>The first row of a file / receiver / name (and kind when pKind is not empty).</summary>
    /// <param name="pFile">File name without extension (ignored when pShape 3).</param>
    /// <param name="pRcv">Receiver text.</param>
    /// <param name="pName">Call name.</param>
    /// <param name="pKind">refs.kind to match, or empty.</param>
    /// <returns>The row; Found is False when none matches.</returns>
    function Site(const pFile, pRcv, pName: string; const pKind: string = ''): TRecvSite;
    /// <summary>The scratch folder.</summary>
    property Fx: TC4Fx read FFx;
    /// <summary>Rows read by ReadSites.</summary>
    property Rows: TArray<TRecvSite> read FRows;
    /// <summary>Merged output of the app index run.</summary>
    property IndexLog: string read FIndexLog;
    /// <summary>The library database exists.</summary>
    property LibOk: Boolean read FLibOk;
    /// <summary>The app database exists.</summary>
    property AppOk: Boolean read FAppOk;
  end;

implementation

uses
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit;

const
  AREA_DIR = 'tests\dltester\areas\v170btestconvt\fixtures\';
  SQL_LIMIT = '2000';
  SHAPE_HELPER = 1;
  SHAPE_AGREED = 2;
  SHAPE_INTRINSIC = 3;
  Q_SHAPE1 = 'SELECT '''' p, r.start_line, r.receiver_text, r.name_text, coalesce(r.external_target,''''), coalesce(t.qualified_name,''''), f.path ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols t ON t.id = c.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.receiver_text <> ''''';
  Q_SHAPE2 = 'SELECT '''' p, f.path, r.receiver_text, r.name_text, coalesce(r.external_target,'''') FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND r.receiver_text <> ''''';
  Q_SHAPE3 = 'SELECT '''' p, r.receiver_text, r.name_text, coalesce(r.external_target,''''), coalesce(t.qualified_name,''''), r.kind, coalesce(r.external_kind,'''') ' +
    'FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols t ON t.id = c.target_symbol_id ' +
    'WHERE r.receiver_text <> '''' AND r.kind IN (''call'',''member-access'')';

constructor TRecvFx.Create(const pTag, pPrefix: string);
begin
  inherited Create;
  FFx:= TC4Fx.Create(pTag);
  var Dir: string:= TDLPaths.Repo(AREA_DIR);
  for var F: string in TDirectory.GetFiles(Dir, pPrefix + '_*.fix') do
  begin
    var Base: string:= ChangeFileExt(ExtractFileName(F), '');
    var P1: Integer:= Base.IndexOf('_');
    var P2: Integer:= Base.IndexOf('_', P1 + 1);
    FFx.Put(Base.Substring(P1 + 1, P2 - P1 - 1) + '\' + Base.Substring(P2 + 1), TFile.ReadAllText(F, TEncoding.ASCII));
  end;
end;

destructor TRecvFx.Destroy;
begin
  FFx.Free;
  inherited;
end;

procedure TRecvFx.IndexBoth;
begin
  FFx.Run(['index', FFx.P('lib'), '--db', FFx.P('lib.sqlite')]);
  FLibOk:= TFile.Exists(FFx.P('lib.sqlite'));
  FIndexLog:= FFx.Run(['index', '--project', FFx.P('app\App.dpr'), '--db', FFx.P('app.sqlite'), '--library-db', FFx.P('lib.sqlite')]).Out;
  FAppOk:= TFile.Exists(FFx.P('app.sqlite'));
end;

function TRecvFx.SiteRows(const pQuery: string; pShape: Integer): TArray<TRecvSite>;
begin
  Result:= nil;
  var T: TTwinRows:= TTwinKit.Sql(FFx, FFx.P('app.sqlite'), pQuery, SQL_LIMIT);
  for var I: Integer:= 0 to T.Count - 1 do
  begin
    var S: TRecvSite;
    S:= Default(TRecvSite);
    S.Found:= True;
    var R: TArray<string>:= T.Rows[I];
    if pShape = SHAPE_HELPER then
    begin
      S.Rcv:= R[2];
      S.Name:= R[3];
      S.Ext:= R[4];
      S.Edge:= R[5];
      S.FileName:= ChangeFileExt(ExtractFileName(R[6]), '');
    end
    else if pShape = SHAPE_AGREED then
    begin
      S.FileName:= ChangeFileExt(ExtractFileName(R[1]), '');
      S.Rcv:= R[2];
      S.Name:= R[3];
      S.Ext:= R[4];
    end
    else
    begin
      S.Rcv:= R[1];
      S.Name:= R[2];
      S.Ext:= R[3];
      S.Edge:= R[4];
      S.Kind:= R[5];
      S.XK:= R[6];
    end;
    Result:= Result + [S];
  end;
end;

procedure TRecvFx.ReadSites(pShape: Integer);
begin
  if pShape = SHAPE_HELPER then
    FRows:= SiteRows(Q_SHAPE1, SHAPE_HELPER)
  else if pShape = SHAPE_AGREED then
    FRows:= SiteRows(Q_SHAPE2, SHAPE_AGREED)
  else
    FRows:= SiteRows(Q_SHAPE3, SHAPE_INTRINSIC);
end;

/// <summary>True when a row is the call site asked for (file, receiver, name and kind compare as PowerShell -eq, case-insensitively; an empty file or kind matches any).</summary>
function Matches(const pSite: TRecvSite; const pFile, pRcv, pName, pKind: string): Boolean;
begin
  Result:= SameText(pSite.Rcv, pRcv) and SameText(pSite.Name, pName);
  if Result and (pFile <> '') then
    Result:= SameText(pSite.FileName, pFile);
  if Result and (pKind <> '') then
    Result:= SameText(pSite.Kind, pKind);
end;

function TRecvFx.Site(const pFile, pRcv, pName, pKind: string): TRecvSite;
begin
  Result:= Default(TRecvSite);
  for var S: TRecvSite in FRows do
    if Matches(S, pFile, pRcv, pName, pKind) then
      Exit(S);
end;

end.

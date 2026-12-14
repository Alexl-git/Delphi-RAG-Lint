unit DLT.V169lspvgdk.Fixture;

/// <summary>1.69 GDK-1 shared fixture: a small project with Markdown-free text documents beside its project
/// file -- settings.ini, app.json, orders.sql, manual.pdf (Flate + plain + image streams) and locked.pdf
/// (encrypted) -- written into a scratch folder.</summary>
/// <remarks>The PDFs are built in code (no binary file in the repo). Category v169lspvgdk.</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common;

type
  /// <summary>Writes the GDK-1 fixture project.</summary>
  TGdkFixture = class
  public
    /// <summary>Writes the project, its units and the text documents into pFx's scratch folder `app`.</summary>
    /// <param name="pFx">The scratch fixture; must not be nil.</param>
    class procedure Write(pFx: TC4Fx);
    /// <summary>A minimal PDF: one object per stream, then an optional /Encrypt trailer.</summary>
    /// <param name="pStreams">Stream contents (plain text before any compression).</param>
    /// <param name="pDicts">The extra dictionary entries of each stream; '/Filter /FlateDecode' compresses it.</param>
    /// <param name="pEncrypt">When true the trailer names /Encrypt.</param>
    /// <returns>The file bytes.</returns>
    class function Pdf(const pStreams, pDicts: array of string; pEncrypt: Boolean): TBytes;
  end;

const
  /// <summary>The fixture's project file, relative to the scratch folder.</summary>
  GDK_PROJECT = 'app\GdkApp.dpr';
  /// <summary>The ini key the unit uGdkCfg reads (as a string literal).</summary>
  GDK_INI_KEY = 'GdkDbPath';

implementation

uses
  System.Classes,
  System.IOUtils,
  System.ZLib;

const
  BYTE_MASK = $FF;

function Latin1Bytes(const pText: string): TBytes;
var
  K: Integer;
begin
  SetLength(Result, Length(pText));
  for K:= 1 to Length(pText) do Result[K - 1]:= Byte(Ord(pText[K]) and BYTE_MASK);
end;

function Deflate(const pData: TBytes): TBytes;
var
  Dst: TBytesStream;
  Z  : TZCompressionStream;
begin
  Dst:= TBytesStream.Create;
  try
    Z:= TZCompressionStream.Create(Dst);
    try
      if Length(pData) > 0 then Z.WriteBuffer(pData[0], Length(pData));
    finally
      Z.Free;
    end;
    Result:= Copy(Dst.Bytes, 0, Dst.Size);
  finally
    Dst.Free;
  end;
end;

class function TGdkFixture.Pdf(const pStreams, pDicts: array of string; pEncrypt: Boolean): TBytes;
var
  K   : Integer;
  Data: TBytes;
  Doc : TBytes;
begin
  if Length(pDicts) <> Length(pStreams) then raise EArgumentException.Create('Pdf: one dictionary per stream');
  Doc:= Latin1Bytes('%PDF-1.4'#10);
  for K:= 0 to High(pStreams) do
  begin
    Data:= Latin1Bytes(pStreams[K]);
    if pDicts[K].Contains('/FlateDecode') then Data:= Deflate(Data);
    Doc:= Doc + Latin1Bytes(IntToStr(K + 1) + ' 0 obj'#10'<< /Length ' + IntToStr(Length(Data)) + ' ' + pDicts[K] +
      ' >>'#10'stream'#10) + Data + Latin1Bytes(#10'endstream'#10'endobj'#10);
  end;
  Doc:= Doc + Latin1Bytes(if pEncrypt then 'trailer'#10'<< /Encrypt 9 0 R >>'#10'%%EOF'#10 else 'trailer'#10'<< >>'#10'%%EOF'#10);
  Result:= Doc;
end;

class procedure TGdkFixture.Write(pFx: TC4Fx);
begin
  pFx.Put('app\GdkApp.dpr',
    'program GdkApp;'#10 +
    'uses'#10 +
    '  uGdkCfg in ''uGdkCfg.pas'','#10 +
    '  uGdkWidget in ''uGdkWidget.pas'';'#10 +
    'begin'#10 +
    'end.'#10);
  pFx.Put('app\uGdkWidget.pas',
    'unit uGdkWidget;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TGdkWidget = class'#10 +
    '  public'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TGdkWidget.Run;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10);
  pFx.Put('app\uGdkCfg.pas',
    'unit uGdkCfg;'#10 +
    'interface'#10 +
    'function LoadDbPath: string;'#10 +
    'function OrderSql: string;'#10 +
    'implementation'#10 +
    'function LoadDbPath: string;'#10 +
    'begin'#10 +
    '  Result:= ''' + GDK_INI_KEY + ''';'#10 +
    'end;'#10 +
    'function OrderSql: string;'#10 +
    'begin'#10 +
    '  Result:= ''SELECT ID FROM GDK_ORDERS'';'#10 +
    'end;'#10 +
    'end.'#10);
  pFx.Put('app\settings.ini',
    '; GDK-1 fixture'#10 +
    '[Database]'#10 +
    GDK_INI_KEY + '=C:\data\gdk.fdb'#10 +
    'Timeout = 30'#10);
  pFx.Put('app\app.json',
    '{'#10 +
    '  "widget": {'#10 +
    '    "class": "TGdkWidget",'#10 +
    '    "sizes": [1, 2]'#10 +
    '  },'#10 +
    '  "name": "demo"'#10 +
    '}'#10);
  pFx.Put('app\orders.sql',
    'CREATE TABLE GDK_ORDERS ('#10 +
    '  ID INTEGER NOT NULL'#10 +
    ');'#10);
  TFile.WriteAllBytes(pFx.P('app\manual.pdf'), Pdf(
    ['BT /F1 12 Tf (The TGdkWidget manual) Tj 0 -14 Td (second line) Tj ET',
     'BT [(Run)-300(it)] TJ ET',
     'BT (bogus image) Tj ET'],
    ['/Filter /FlateDecode', '', '/Subtype /Image /Filter /FlateDecode'], False));
  TFile.WriteAllBytes(pFx.P('app\locked.pdf'), Pdf(['BT (secret words) Tj ET'], [''], True));
end;

end.

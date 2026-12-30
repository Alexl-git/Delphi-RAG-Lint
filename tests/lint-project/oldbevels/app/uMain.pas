unit uMain;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, RzPanel, uPanels, uPart, uNotIndexed;

type
  TMainForm = class(TForm)
    HitDefault: TPanel;
    HitLowered: TPanel;
    HitInner: TPanel;
    QuietNone: TPanel;
    QuietSpace: TPanel;
    HitKindOfPanel: TPanel;
    QuietThinLine: TPanel;
    QuietInCode: TPanel;
    HitPlain: TPlainPanel;
    HitLoud: TLoudPanel;
    HitNamed: TNamedPanel;
    QuietNamed: TNamedFrame;
    QuietFlat: TFlatPanel;
    QuietFlatter: TFlatterPanel;
    HitFlatRaised: TFlatPanel;
    QuietConstructor: TSilentPanel;
    QuietPainted: TPaintedPanel;
    HitFramed: TFramedPanel;
    QuietGhost: TGhostPanel;
    QuietGhostWritten: TGhostPanel;
    QuietNoClass: TNowherePanel;
    HitLine: TBevel;
    HitOwnLine: TOwnBevel;
    QuietSpacer: TBevel;
    QuietMemo: TMemo;
    HitMemo: TMemo;
    QuietFlatMemo: TMemo;
    QuietNoEdges: TMemo;
    QuietNoCuts: TMemo;
    HitBar: TControlBar;
    HitRaize: TRzPanel;
    HitRaizeDefault: TRzPanel;
    QuietRaize: TRzPanel;
    Part: TPart;
    procedure FormCreate(Sender: TObject);
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

procedure TMainForm.FormCreate(Sender: TObject);
begin
  QuietInCode.BevelOuter := bvNone;
  // HitDefault.BevelOuter := bvNone;
end;

end.

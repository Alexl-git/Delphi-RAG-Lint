unit SiteForm;

{ Fixture of tests\autotest\run_v161_SITE2_depth.ps1: a form whose button is wired in its .dfm. }

interface

uses
  Vcl.Forms, Vcl.StdCtrls, SiteCore;

type
  /// <summary>The order form.</summary>
  TSiteForm = class(TForm)
    Button1: TButton;
    /// <summary>Loads the store.</summary>
    /// <param name="Sender">The button.</param>
    procedure Button1Click(Sender: TObject);
  private
    FStore: TStore;
  end;

implementation

{$R *.dfm}

procedure TSiteForm.Button1Click(Sender: TObject);
begin
  FStore.Load;
end;

end.
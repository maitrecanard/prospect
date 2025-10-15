#!/bin/bash
# ==========================================
# 🤖 Script de génération du pack Agent IA Laravel
# Avec module d'import CSV des leads
# ==========================================

GREEN='\033[0;32m'
NC='\033[0m'

PROJECT_DIR="/var/www/html/ia-freelance-agent"

echo -e "${GREEN}=== Génération du pack IA Freelance Agent avec Import CSV ===${NC}"
cd $PROJECT_DIR

# 1. Créer les dossiers nécessaires
mkdir -p app/Models app/Services app/Jobs app/Console/Commands database/migrations storage/app

# 2. Exemple de fichier CSV
cat > storage/app/leads.csv << 'EOF'
company_name,contact_name,email
Société Alpha,Jean Dupont,contact@alpha.com
WebCréa SARL,Lisa Bernard,contact@webcrea.ch
InnovDev SA,Marc Lenoir,info@innovdev.ch
EOF

echo -e "${GREEN}✅ Exemple de leads créé : storage/app/leads.csv${NC}"

# 3. Migration : create_leads_table.php
cat > database/migrations/2025_01_01_000000_create_leads_table.php << 'EOF'
<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void {
        Schema::create('leads', function (Blueprint $table) {
            $table->id();
            $table->string('company_name');
            $table->string('contact_name')->nullable();
            $table->string('email')->nullable();
            $table->string('status')->default('new');
            $table->timestamps();
        });
    }

    public function down(): void {
        Schema::dropIfExists('leads');
    }
};
EOF

# 4. Modèle Lead.php
cat > app/Models/Lead.php << 'EOF'
<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Lead extends Model {
    use HasFactory;

    protected $fillable = [
        'company_name',
        'contact_name',
        'email',
        'status'
    ];
}
EOF

# 5. Service ProspectAIService.php
cat > app/Services/ProspectAIService.php << 'EOF'
<?php

namespace App\Services;

use OpenAI\Laravel\Facades\OpenAI;

class ProspectAIService {
    public function generateMessage(string $company, string $service): string {
        $prompt = "Rédige un court message de prospection professionnel et amical en français pour une PME nommée {$company}. 
        Présente-toi comme développeur PHP/Laravel proposant des services d'automatisation et de création d'API. 
        Le ton doit être humain et orienté solution, avec une phrase d'accroche personnalisée.";

        $response = OpenAI::completions()->create([
            'model' => 'gpt-3.5-turbo-instruct',
            'prompt' => $prompt,
            'max_tokens' => 200,
            'temperature' => 0.7,
        ]);

        return trim($response['choices'][0]['text'] ?? '');
    }
}
EOF

# 6. Job SendProspectionEmail.php
cat > app/Jobs/SendProspectionEmail.php << 'EOF'
<?php

namespace App\Jobs;

use App\Models\Lead;
use App\Services\ProspectAIService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Mail;

class SendProspectionEmail implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    protected $lead;

    public function __construct(Lead $lead)
    {
        $this->lead = $lead;
    }

    public function handle(ProspectAIService $ai)
    {
        $message = $ai->generateMessage($this->lead->company_name, 'API & automatisation');

        if (!$this->lead->email) {
            return;
        }

        Mail::raw($message, function ($mail) {
            $mail->to($this->lead->email)
                 ->subject('Proposition de collaboration - Développeur PHP/Laravel');
        });

        $this->lead->update(['status' => 'sent']);
    }
}
EOF

# 7. Commande artisan SendProspectionEmails.php
cat > app/Console/Commands/SendProspectionEmails.php << 'EOF'
<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use App\Models\Lead;
use App\Jobs\SendProspectionEmail;

class SendProspectionEmails extends Command
{
    protected $signature = 'prospection:send';
    protected $description = 'Envoie automatiquement les e-mails de prospection aux leads disponibles.';

    public function handle()
    {
        $leads = Lead::where('status', 'new')->limit(10)->get();

        foreach ($leads as $lead) {
            SendProspectionEmail::dispatch($lead);
            $this->info("E-mail de prospection envoyé à {$lead->company_name}");
        }
    }
}
EOF

# 8. Commande artisan ImportLeads.php
cat > app/Console/Commands/ImportLeads.php << 'EOF'
<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use App\Models\Lead;

class ImportLeads extends Command
{
    protected $signature = 'import:leads {file=storage/app/leads.csv}';
    protected $description = 'Importe les leads depuis un fichier CSV';

    public function handle()
    {
        $file = $this->argument('file');

        if (!file_exists($file)) {
            $this->error("Fichier introuvable : $file");
            return;
        }

        $handle = fopen($file, 'r');
        $header = fgetcsv($handle);

        while (($data = fgetcsv($handle)) !== false) {
            $leadData = array_combine($header, $data);
            Lead::updateOrCreate(
                ['email' => $leadData['email']],
                [
                    'company_name' => $leadData['company_name'],
                    'contact_name' => $leadData['contact_name'],
                    'status' => 'new'
                ]
            );
        }

        fclose($handle);
        $this->info('✅ Import des leads terminé avec succès !');
    }
}
EOF

# 9. Rappel pour Kernel
echo -e "${GREEN}⚙️ Ajoute ceci dans app/Console/Kernel.php :${NC}"
echo -e "\nprotected function schedule(\Illuminate\Console\Scheduling\Schedule \$schedule)\n{\n    \$schedule->command('prospection:send')->dailyAt('09:00');\n}\n"

# 10. Création du pack ZIP
cd /var/www/html
sudo zip -r ia-freelance-agent-pack.zip ia-freelance-agent > /dev/null

echo -e "${GREEN}✅ Pack créé : /var/www/html/ia-freelance-agent-pack.zip${NC}"
echo -e "${GREEN}🚀 Agent IA prêt avec import CSV automatique !${NC}"
echo -e "${GREEN}💡 Pour importer des leads : php artisan import:leads${NC}"

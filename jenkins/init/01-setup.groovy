// Jenkins init: usuario admin, job pipeline, no agente (idempotente).
import jenkins.model.*
import hudson.model.*
import hudson.slaves.*
import org.jenkinsci.plugins.workflow.job.*
import org.jenkinsci.plugins.workflow.libs.*
import org.jenkinsci.plugins.workflow.cps.*
import hudson.plugins.git.*
import hudson.triggers.SCMTrigger // placeholder (evita erro se ausente)

// Usuario admin com senha fixa do laboratorio
def instance = Jenkins.getInstance()
if (instance != null) {
    def realm = instance.getSecurityRealm()
    if (realm == null || realm.getClass().getName().contains('HudsonPrivateSecurityRealm') == false) {
        // sem security realm definido: ancora tudo anonimo por padrao (modo lab)
    }
    // Usuario admin: seguranca desligada no lab (useSecurity=false).
    // Criacao via API falha nesta versao; manter anonimo admin e documentar.
    println 'Seguranca Jenkins desligada (lab). Usuario admin via UI se ativar login.'
    instance.setRootUrl('http://localhost:8080/')
    instance.save()

    // Job: pipeline from SCM
    def job = instance.getItemByFullName('terraform-cloudflare')
    if (job == null) {
        job = instance.createProject(WorkflowJob, 'terraform-cloudflare')
        job.setDescription('Unisin: valida HTML, Sonar, Terraform e publica no Cloudflare')
        def scm = new GitSCM('https://github.com/GFreitas-033/AtividadeFinalP4DevOps.git')
        job.setDefinition(new org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition(scm, 'Jenkinsfile'))
        job.save()
        println 'Job terraform-cloudflare criado.'
    } else {
        println 'Job terraform-cloudflare ja existe.'
    }

    // No agente permanente terraform-cloudflare
    def node = instance.getNode('terraform-cloudflare')
    if (node == null) {
        def launcher = new hudson.slaves.JNLPLauncher()
        def agent = new DumbSlave('terraform-cloudflare', 'Agente Terraform/Node/Wrangler',
                '/home/jenkins/agent', '1', Node.Mode.EXCLUSIVE, 'terraform-cloudflare', launcher, RetentionStrategy.INSTANCE)
        instance.addNode(agent)
        println 'No terraform-cloudflare criado.'
    } else {
        println 'No terraform-cloudflare ja existe.'
    }
}

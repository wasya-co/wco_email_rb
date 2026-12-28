
namespace :wco_email do

  desc "clean contexts"
  task clean_contexts: :environment do
    WcoEmail::Context.each do |ttt|
      if !ttt.lead
        ttt.delete
      end
    end
  end

  desc 'clean email actions'
  task clean_email_actions: :environment do
    WcoEmail::EmailAction.each do |act|
      if !act.lead
        act.delete
      end
    end
  end

  ## _TODO: implement
  desc 'clean spam'
  task clean_spam: :environment do
  end

  ## _TODO: implement
  desc 'clean trash'
  task clean_trash: :environment do
  end



  desc 'email actions, send and roll'
  task run_email_actions: :environment do
    puts! "Starting wco_email:run_email_actions..."
    while true do

      schs = WcoEmail::EmailAction.active.where({ :perform_at.lte => Time.now })
      print "[#{schs.length}]" if schs.length != 0
      schs.each do |sch|

        sch.send_and_roll

        print "[#{sch.id}]^"
        sleep 15
      end

      print '.'
      sleep 15
    end
  end


  desc "seed"
  task :seed => :environment do

    Wco::Tag::REQUIRED_TAGS.each do |slug|
      Wco::Tag.find_or_create_by({ slug: slug })
    end

    stub = WcoEmail::MessageStub.new({ bucket: 'wco-email-ses-development',
                                       object_key: '2021-10-18T18_41_17Fanand_phoenixwebgroup_co' })

    Wco::Profile.find_or_create_by({ email: 'piousbox@gmail.com' })

    blank_email_template = WcoEmail::EmailTemplate.find_or_create_by({ slug: 'blank' })


    wasyaco  = Wco::Leadset.find_or_create_by!({ company_url: 'wasya.co' })
    gmail    = Wco::Leadset.find_or_create_by({  company_url: 'gmail.com' })

    poxlovi  = Wco::Lead.find_or_create_by!({ email: 'poxlovi@gmail.com' })
    piousbox = Wco::Lead.find_or_create_by!({ email: 'piousbox@gmail.com' })
    victor   = Wco::Lead.find_or_create_by!({ email: 'victor@wasya.co' })

    puts 'done'
  end



  desc 'send contexts'
  task send_contexts: :environment do
    puts! "Starting wco_email:send_contexts... #{Rails.env}"
    while true do

      ctxs = WcoEmail::Context.scheduled.notsent
      print "[#{ctxs.length}]" if ctxs.length != 0
      ctxs.map do |ctx|

        unsub = WcoEmail::Unsubscribe.where({ lead_id: ctx.lead_id, template_id: ctx.email_template_id }).first
        if unsub
          puts! 'This user is unsubscribed; the context cannot be sent.' if DEBUG
          email_action_template_ids = WcoEmail::EmailActionTemplate.where({ email_template_id: ctx.email_template_id }).map(&:id)
          schs = WcoEmail::EmailAction.active.where({
            lead_id: ctx.lead_id,
            :email_action_template_id.in => email_action_template_ids,
          })
          schs.update({ status: WcoEmail::EmailAction::STATUS_UNSUBSCRIBED })
          ctx.update({
            unsubscribed_at: Time.now.to_s,
          })
        else
          ctx.update({
            sent_at: Time.now.to_s,
          })
          out = WcoEmail::ApplicationMailer.send_context_email( ctx[:id].to_s )
          Rails.env.production? ? out.deliver_later : out.deliver_now
        end

        print "[#{ctx.id}]^"
        sleep 15
      end

      print '.'
      sleep 15

    end
  end

end
